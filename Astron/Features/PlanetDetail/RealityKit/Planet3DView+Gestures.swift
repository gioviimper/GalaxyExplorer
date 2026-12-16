import RealityKit
import UIKit
import simd

// Gestures behavior for the shared planet scene coordinator.
extension Planet3DView.Coordinator {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var target = touch.view
        while let current = target {
            if current is UIControl { return false }
            target = current.superview
        }
        return true
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        (gestureRecognizer is UIPanGestureRecognizer && otherGestureRecognizer is UIPinchGestureRecognizer)
            || (gestureRecognizer is UIPinchGestureRecognizer
                && otherGestureRecognizer is UIPanGestureRecognizer)
    }

    @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
        if gesture.state == .began {
            stopInertia()
            rotationTravel = 0
            surfaceTravel = 0
            lastSurfacePulse = 0
            isDraggingSurface = orbital?.surfacePoint(at: gesture.location(in: renderView)) != nil
            if isDraggingSurface {
                prepareSurfaceHaptics()
                planetContact()
                lastSurfacePulse = CACurrentMediaTime()
            }
        }
        guard gesture.state == .began || gesture.state == .changed || gesture.state == .ended else {
            isDraggingSurface = false
            surfaceTravel = 0
            stopInertia()
            return
        }
        let translation = gesture.translation(in: gesture.view)
        rotationTravel += Float(hypot(translation.x, translation.y)) * 0.005
        rotatePlanet(
            horizontal: Float(translation.x) * 0.005,
            vertical: Float(translation.y) * 0.005)
        if gesture.state == .changed {
            updateSurfaceHaptics(translation: translation, velocity: gesture.velocity(in: gesture.view))
        }
        gesture.setTranslation(.zero, in: gesture.view)
        if gesture.state == .ended {
            // One content change per deliberate drag, never for taps or inertia.
            if rotationTravel >= 0.45, parent.isInteractionEnabled {
                parent.onRotationCompleted?()
            }
            rotationTravel = 0
            // Direct manipulation remains available; automatic spinning stops for reduced motion.
            if UIAccessibility.isReduceMotionEnabled || UIAccessibility.isVoiceOverRunning {
                isDraggingSurface = false
                stopInertia()
                return
            }
            isDraggingSurface = false
            surfaceTravel = 0
            let velocity = gesture.velocity(in: gesture.view)
            angularVelocity = CGPoint(x: velocity.x * 0.005, y: velocity.y * 0.005)
        }
    }

    func stopInertia() {
        angularVelocity = .zero
    }

    func updateInertia(deltaTime: TimeInterval) {
        guard angularVelocity != .zero else { return }
        let delta = min(deltaTime, 1.0 / 20.0)
        rotatePlanet(
            horizontal: Float(angularVelocity.x * delta),
            vertical: Float(angularVelocity.y * delta))
        // Time-based decay keeps inertia consistent across refresh rates.
        angularVelocity.x *= pow(0.87, delta * 60)
        angularVelocity.y *= pow(0.87, delta * 60)
        if abs(angularVelocity.x) < 0.006 && abs(angularVelocity.y) < 0.006 { stopInertia() }
    }

    // Compose rotations in view axes, allowing full turns beyond both poles.
    func rotatePlanet(horizontal: Float, vertical: Float) {
        guard let planetNode = orbital?.globe else { return }
        let yaw = simd_quatf(angle: horizontal, axis: SIMD3<Float>(0, 1, 0))
        let pitch = simd_quatf(angle: vertical, axis: SIMD3<Float>(1, 0, 0))
        planetNode.orientation = simd_normalize(yaw * pitch * planetNode.orientation)
    }

    @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        if gesture.state == .began {
            stopInertia()
            orbital?.beginZoom(at: gesture.location(in: renderView))
            pinchStartDistance = orbital?.cameraOffset.z ?? 13
            zoomTravel = 0
            lastZoomPulse = CACurrentMediaTime()
            zoomFeedback.prepare()
            if parent.hapticsEnabled { zoomFeedback.impactOccurred(intensity: 0.75) }
        }
        guard gesture.state == .began || gesture.state == .changed || gesture.state == .ended else {
            zoomTravel = 0
            return
        }
        guard let orbital, gesture.scale.isFinite, gesture.scale > 0 else { return }
        var position = orbital.cameraOffset
        let previousZ = position.z
        // Use the cumulative scale from the start of this pinch, independent
        // of how many touch events arrive between two rendered frames.
        let newZ = max(1.8, min(20, pinchStartDistance / Float(gesture.scale)))
        position.z = newZ
        orbital.moveCamera(to: position)

        if abs(newZ - previousZ) > 0.0001 {
            let now = CACurrentMediaTime()
            let reachedLimit =
                (newZ <= 1.8 && previousZ > 1.8)
                || (newZ >= 20 && previousZ < 20)
            // Measure actual relative zoom: holding at a limit produces no buzzing.
            zoomTravel += abs(log(newZ / previousZ))
            if reachedLimit {
                planetContact()
                zoomTravel = 0
                lastZoomPulse = now
            } else if zoomTravel >= 0.035 && now - lastZoomPulse >= 0.08 {
                let speed = min(1, abs(gesture.velocity) / 3)
                if parent.hapticsEnabled { zoomFeedback.impactOccurred(intensity: 0.55 + speed * 0.4) }
                zoomFeedback.prepare()
                zoomTravel = 0
                lastZoomPulse = now
            }
        }
        if gesture.state == .ended { zoomTravel = 0 }
    }

    func apply(_ request: PlanetViewRequest) {
        guard lastRequestID != request.id, parent.isInteractionEnabled else { return }
        lastRequestID = request.id
        stopInertia()
        guard let orbital else { return }
        var position = orbital.cameraOffset
        switch request.action {
        case .rotateLeft: rotatePlanet(horizontal: -0.25, vertical: 0)
        case .rotateRight: rotatePlanet(horizontal: 0.25, vertical: 0)
        case .rotateUp: rotatePlanet(horizontal: 0, vertical: -0.25)
        case .rotateDown: rotatePlanet(horizontal: 0, vertical: 0.25)
        case .zoomIn: position.z = max(1.8, position.z / 1.25)
        case .zoomOut: position.z = min(20, position.z * 1.25)
        case .reset:
            position.z = 13
            orbital.resetOrientation()
        }
        orbital.moveCamera(to: position)
        pulse(0.55)
    }

    @objc func handleTap(_ gesture: UITapGestureRecognizer) {
        stopInertia()
        guard let uv = orbital?.surfacePoint(at: gesture.location(in: renderView)) else { return }
        planetContact()
        parent.onSurfaceTapped?(uv)
    }
}
