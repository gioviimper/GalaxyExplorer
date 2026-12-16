@preconcurrency import MetalKit
import RealityKit
import UIKit

/// A virtual camera keeps planetary exploration independent of AR tracking and camera permissions.
@MainActor
final class OrbitalRenderer: NSObject, MTKViewDelegate {
    let view: MTKView
    private let renderer: RealityRenderer
    private var framePending = false
    private var lastDraw: CFTimeInterval?
    var beforeFrame: ((TimeInterval) -> Void)?
    var afterFrame: (() -> Void)?

    private(set) var displayedPose: Pose?
    let camera = PerspectiveCamera()
    private(set) var cameraOffset: SIMD3<Float> = [0, 0, 13]
    private var ringFocus: SIMD3<Float>?
    private var focusDistance: Float = 13
    private let ringBands: [PlanetRingBand]
    let globe = Entity()
    private let disk: ModelEntity
    private let halo: ModelEntity
    private var surface: CustomMaterial
    private var atmosphere: CustomMaterial
    private let order: Int
    private var fragments: [(entity: Entity, period: Float)] = []
    private var loops: [Entity] = []
    private var lastCycle = Array(repeating: -1, count: 4)
    private var moving = false
    private var previousDistance: Float = -1
    private var previousTime: CFTimeInterval?
    private var elapsed: Float = 0

    // The host presents an error if required resources are unavailable.
    init?(planet: Planet) {
        guard let device = MTLCreateSystemDefaultDevice(), let library = device.makeDefaultLibrary()
        else { return nil }

        order = planet.order
        ringBands = planet.rings
        let solar = planet.kind == .star
        do {
            guard let material = try PlanetSurfaceMaterial.make(for: planet, library: library)
            else { return nil }
            surface = material
            atmosphere = try CustomMaterial(
                surfaceShader: .init(named: "orbitalHalo", in: library), lightingModel: .unlit)
            atmosphere.blending = .transparent(opacity: .init(floatLiteral: 1))
            disk = ModelEntity(mesh: .generateSphere(radius: 1), materials: [surface])
            halo = ModelEntity(mesh: .generateSphere(radius: solar ? 1.6 : 1.019), materials: [atmosphere])
            renderer = try RealityRenderer()
            view = MTKView(frame: .zero, device: device)
            super.init()
            view.isPaused = true
            view.framebufferOnly = false
            view.colorPixelFormat = .bgra8Unorm_srgb
            view.preferredFramesPerSecond = 60
            view.delegate = self
            renderer.cameraSettings.colorBackground = .color(UIColor.black.cgColor)
            renderer.cameraSettings.isToneMappingEnabled = false
            let anchor = Entity()
            camera.camera.fieldOfViewInDegrees = 22
            camera.camera.fieldOfViewOrientation = .vertical
            camera.camera.near = 0.05
            camera.camera.far = 200
            anchor.addChild(camera)
            anchor.addChild(globe)
            globe.addChild(disk)
            // Mercury has no visible atmospheric shell.
            if planet.id != "mercury" && planet.kind != .moon { globe.addChild(halo) }
            fragments = try OrbitalRings.install(on: globe, planet: planet, library: library, detailed: true)
            if solar {
                for _ in 0..<4 {
                    let loop = try SolarProminence.makeLoop()
                    loop.isEnabled = false
                    loops.append(loop)
                    globe.addChild(loop)
                }
            }
            // One inward-facing mesh keeps distant stars independent of zoom.
            var sky = try CustomMaterial(
                surfaceShader: .init(named: "orbitalStars", in: library), lightingModel: .unlit)
            sky.faceCulling = .front
            anchor.addChild(ModelEntity(mesh: .generateSphere(radius: 100), materials: [sky]))
            updateMaterials()
            renderer.entities.append(anchor)
            renderer.activeCamera = camera
            resetOrientation()
            moveCamera(to: [0, 0, 13])
        } catch {
            print("Orbital renderer unavailable: \(error)")
            return nil
        }
    }

    // MARK: - Camera and ring focus

    func resetOrientation() {
        ringFocus = nil
        globe.orientation = OrbitalRings.orientation(order: order)
    }

    // A pinch over the ring targets the intersection with its equatorial plane.
    // Keep an ordinary centered zoom when the gesture starts over the disk.
    func beginZoom(at point: CGPoint) {
        guard !ringBands.isEmpty, let pose = displayedPose, ringFocus == nil,
            surfacePoint(at: point) == nil
        else { return }
        let normal = pose.rotation.act([0, 1, 0])
        let direction = pose.direction(at: point)
        let denominator = simd_dot(normal, direction)
        guard abs(denominator) > 0.001 else { return }
        let distance = -simd_dot(pose.eye, normal) / denominator
        guard distance > 0 else { return }
        let hit = pose.eye + direction * distance
        let radius = Double(simd_length(hit))
        guard
            ringBands.contains(where: {
                radius >= $0.innerRadius - 0.12 && radius <= $0.outerRadius + 0.12
            })
        else { return }
        ringFocus = hit
        focusDistance = cameraOffset.z
    }

    // Optical zoom keeps the camera outside the rings. Returning to the original
    // distance recenters the globe and releases the selected patch of the ring.
    func moveCamera(to position: SIMD3<Float>) {
        cameraOffset = position
        if let ringFocus, position.z < focusDistance {
            let ratio = position.z / focusDistance
            let blend = min(1, (1 - ratio) * 1.65)
            let eye = SIMD3<Float>(position.x, position.y, focusDistance)
            camera.look(at: ringFocus * blend, from: eye, relativeTo: nil)
            camera.camera.fieldOfViewInDegrees = 360 / .pi * atan(tan(11 * .pi / 180) * ratio)
        } else {
            if position.z > focusDistance + 0.01 { ringFocus = nil }
            camera.camera.fieldOfViewInDegrees = 22
            camera.look(at: .zero, from: position, relativeTo: nil)
        }
        guard !fragments.isEmpty else { return }
        let distance = simd_length(position)
        guard abs(distance - previousDistance) > 0.001 else { return }
        previousDistance = distance
        let close = min(1, max(0, (15 - distance) / 7))
        for fragment in fragments {
            fragment.entity.isEnabled = close > 0.01
            fragment.entity.components.set(OpacityComponent(opacity: close * close * (3 - 2 * close)))
        }
    }

    // MARK: - Material animation

    // Only motion state changes require a new uniform. The Earth halo uses
    // orbital order while its cloud shader expects a simple motion flag.
    private func updateMaterials() {
        let mode: Float = order == 0 || order == 3 ? (moving ? 1 : 0) : Float(order) * (moving ? 1 : -1)
        surface.custom.value.w = mode
        atmosphere.custom.value.w = order == 3 ? 3 : mode
        disk.model?.materials = [surface]
        halo.model?.materials = [atmosphere]
    }

    func setMotion(_ enabled: Bool) {
        guard moving != enabled else { return }
        moving = enabled
        previousTime = nil
        updateMaterials()
        if !enabled { loops.forEach { $0.isEnabled = false } }
    }

    // Each eruption remains attached to the Sun
    // while the user rotates it, then starts a new cycle near the visible limb.
    func animate(at time: CFTimeInterval) {
        guard moving, !loops.isEmpty || !fragments.isEmpty else { return }
        elapsed += Float(min(0.1, time - (previousTime ?? time)))
        previousTime = time
        // Inner and outer bands advance independently, preserving the paused phase.
        for fragment in fragments where fragment.entity.isEnabled {
            fragment.entity.orientation = simd_quatf(
                angle: elapsed * 2 * .pi / fragment.period, axis: [0, 1, 0])
        }
        for (index, loop) in loops.enumerated() {
            let age = elapsed - Float(index) * 2.8
            guard age >= 0 else { continue }
            let period = 11.5 + Float(index) * 0.6
            let cycle = Int(age / period)
            let progress = age.truncatingRemainder(dividingBy: period) / (4.8 + Float(index) * 0.4)
            loop.isEnabled = progress < 1
            guard loop.isEnabled else { continue }
            if lastCycle[index] != cycle {
                lastCycle[index] = cycle
                let angle = Float.random(in: 0..<(2 * .pi))
                let rotation =
                    globe.orientation.inverse * camera.orientation
                    * simd_quatf(angle: angle, axis: [0, 0, 1])
                loop.orientation = rotation
                loop.position = rotation.act([0, 0.989, 0])
            }
            let envelope = max(0, sin(pow(progress, 0.7) * .pi))
            loop.scale = [1, 0.04 + 0.96 * envelope, 1]
            loop.components.set(OpacityComponent(opacity: pow(envelope, 0.65)))
        }
    }

    // MARK: - Frame presentation

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        lastDraw = nil
    }

    func draw(in view: MTKView) {
        guard !framePending, view.window != nil, view.bounds.height > 0,
            let drawable = view.currentDrawable
        else { return }
        let now = CACurrentMediaTime()
        let delta = min(0.1, now - (lastDraw ?? now))
        lastDraw = now
        beforeFrame?(delta)
        animate(at: now)
        let fov = camera.camera.fieldOfViewInDegrees * .pi / 180
        let pose = Pose(
            eye: camera.position, facing: camera.orientation, rotation: globe.orientation,
            size: view.bounds.size, focalLength: Float(view.bounds.height) / (2 * tan(fov / 2)))
        do {
            // Submit at most one frame. New input is folded into the next frame
            // instead of building a queue of obsolete camera poses.
            let output = try RealityRenderer.CameraOutput(.singleProjection(colorTexture: drawable.texture))
            framePending = true
            try renderer.updateAndRender(
                deltaTime: delta, cameraOutput: output,
                onComplete: { [weak self] _ in
                    drawable.present()
                    guard let self else { return }
                    Task { @MainActor in
                        self.framePending = false
                        self.displayedPose = pose
                        self.afterFrame?()
                    }
                })
        } catch {
            framePending = false
            print("RealityKit frame failed: \(error)")
        }
    }

    // Intersect the actual unit sphere, ignoring atmosphere, stars and plasma.
    func surfacePoint(at point: CGPoint) -> CGPoint? {
        guard let pose = displayedPose else { return nil }
        let ray = (origin: pose.eye, direction: pose.direction(at: point))
        let b = simd_dot(ray.origin, ray.direction)
        let discriminant = b * b - simd_length_squared(ray.origin) + 1
        guard discriminant >= 0, b < 0 else { return nil }
        let hit = ray.origin - ray.direction * (b + sqrt(discriminant))
        let n = pose.rotation.inverse.act(simd_normalize(hit))
        return CGPoint(
            x: CGFloat(0.5 + atan2(n.x, n.z) / (2 * .pi)),
            y: CGFloat(acos(min(1, max(-1, n.y))) / .pi))
    }
}
