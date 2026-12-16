import CoreHaptics
import CoreMotion
import RealityKit
import UIKit
import simd

// Motion behavior for the shared planet scene coordinator.
extension Planet3DView.Coordinator {
    func startImmersion() {
        guard !immersionStarted else { return }
        immersionStarted = true
        let center = NotificationCenter.default
        // SwiftUI starts and stops immersion as this window changes scene phase.
        center.addObserver(
            self, selector: #selector(refreshMotion),
            name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
        center.addObserver(
            self, selector: #selector(refreshMotion),
            name: UIAccessibility.voiceOverStatusDidChangeNotification, object: nil)
        center.addObserver(
            self, selector: #selector(refreshCalloutAppearance),
            name: UIContentSizeCategory.didChangeNotification, object: nil)
        touchFeedback.prepare()
        planetImpact.prepare()
        surfaceFallback.prepare()
        if parent.showsCallouts { installCallouts() }
        refreshMotion()
    }

    func stopImmersion() {
        immersionStarted = false
        NotificationCenter.default.removeObserver(self)
        suspendMotion()
    }

    @objc func suspendMotion() {
        orbital?.setMotion(false)
        zoomTravel = 0
        lastZoomPulse = 0
        isDraggingSurface = false
        surfaceTravel = 0
        try? surfacePlayer?.stop(atTime: CHHapticTimeImmediate)
        surfacePlayer = nil
        surfaceEngine?.stop(completionHandler: nil)
        stopObservingFrames()
        motionManager.stopDeviceMotionUpdates()
        referenceAttitude = nil
        motionOrientation = nil
        parallax = .zero
        if let orbital { orbital.moveCamera(to: [0, 0, orbital.cameraOffset.z]) }
        stopInertia()
    }

    @objc func refreshMotion() {
        suspendMotion()
        if immersionStarted {
            observeFrames()
        }
        orbital?.setMotion(
            immersionStarted
                && !UIAccessibility.isReduceMotionEnabled
                && !UIAccessibility.isVoiceOverRunning
        )
        guard immersionStarted,
            !UIAccessibility.isReduceMotionEnabled,
            !UIAccessibility.isVoiceOverRunning,
            motionManager.isDeviceMotionAvailable
        else { return }
        motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
        motionManager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) {
            [weak self] motion, error in
            guard let self else { return }
            guard error == nil, let motion else {
                // A sensor failure only disables parallax. Touch and RealityKit
                // frame updates must continue even when attitude data is unavailable.
                self.motionManager.stopDeviceMotionUpdates()
                return
            }
            guard self.renderView?.window != nil, let orbital = self.orbital else { return }
            let offsetPosition = orbital.cameraOffset
            let q = motion.attitude.quaternion
            let attitude = simd_quatf(ix: Float(q.x), iy: Float(q.y), iz: Float(q.z), r: Float(q.w))
            let scene = self.renderView?.window?.windowScene
            let orientation: UIInterfaceOrientation
            if #available(iOS 26.0, *) {
                orientation = scene?.effectiveGeometry.interfaceOrientation ?? .portrait
            } else {
                orientation = scene?.interfaceOrientation ?? .portrait
            }
            if self.referenceAttitude == nil || self.motionOrientation != orientation {
                self.referenceAttitude = attitude
                self.motionOrientation = orientation
            }
            guard let reference = self.referenceAttitude else { return }
            let direction = (reference.inverse * attitude).act(SIMD3<Float>(0, 0, 1))
            var offset = SIMD2<Float>(direction.x, direction.y)
            switch orientation {
            case .landscapeLeft: offset = SIMD2<Float>(offset.y, -offset.x)
            case .landscapeRight: offset = SIMD2<Float>(-offset.y, offset.x)
            case .portraitUpsideDown: offset = -offset
            default: break
            }
            let target = simd_clamp(
                offset * 0.7, SIMD2<Float>(repeating: -0.28), SIMD2<Float>(repeating: 0.28))
            self.parallax += (target - self.parallax) * 0.12
            if abs(offsetPosition.x - self.parallax.x) + abs(offsetPosition.y - self.parallax.y) < 0.0005 {
                return
            }
            orbital.moveCamera(to: [self.parallax.x, self.parallax.y, offsetPosition.z])
        }
    }
}
