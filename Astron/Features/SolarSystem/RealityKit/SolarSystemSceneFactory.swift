import Metal
import RealityKit
import UIKit

// Distances and body sizes are compressed for a phone-sized viewport.
@MainActor
enum SolarSystemSceneFactory {
    // Keep satellite selection separate from the Sun-centered orbit table.
    static let selectableBodies = Planet.all + [.moon]

    final class Components {
        private let lunarPivot = Entity()
        // One lunar revolution takes 16 seconds. All planets share the same clock.
        private let daysPerSecond = 27.32166 / 16.0
        private var elapsedDays = 0.0

        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        let system = Entity()
        let camera = PerspectiveCamera()
        var bodies: [String: ModelEntity] = [:]
        private var paths: [(center: Entity, orbit: PlanetOrbit, scale: Double)] = []
        private var spins: [(body: Entity, period: Float)] = []

        init() {
            view.environment.background = .color(.black)
            view.renderOptions.insert(.disableMotionBlur)
            camera.camera.fieldOfViewInDegrees = 44
            camera.camera.near = 0.1
            camera.camera.far = 1500
            let root = AnchorEntity(world: .zero)
            root.addChild(system)
            root.addChild(camera)
            view.scene.addAnchor(root)
        }

        // Convert ecliptic coordinates into RealityKit's Y-up frame.
        private func sceneVector(_ vector: SIMD3<Double>) -> SIMD3<Float> {
            SIMD3(Float(vector.x), Float(vector.z), -Float(vector.y))
        }

        func add(_ body: ModelEntity, planet: Planet, radius: Float, orbit: PlanetOrbit?) {
            let center = Entity()
            system.addChild(center)
            center.addChild(body)
            bodies[planet.id] = body
            // Spin is visually slowed independently of orbital time.
            let periods: [Float] = [95, 155, -180, 62, 65, 29, 32, -46, 43]
            spins.append((body, periods[planet.order]))
            guard let orbit else { return }
            let scale = Double(radius) / orbit.semiMajorAxis
            center.position = sceneVector(orbit.position() * scale)
            paths.append((center, orbit, scale))

            // Apply the same axes and focus offset to the guide and the moving body.
            guard let mesh = try? OrbitalRings.annulus(inner: radius - 0.032, outer: radius + 0.032)
            else { return }
            var material = UnlitMaterial(color: UIColor(white: 0.26, alpha: 1))
            material.faceCulling = .none
            let guide = ModelEntity(mesh: mesh, materials: [material])
            let x = sceneVector(orbit.periapsis)
            let z = -sceneVector(orbit.transverse)
            guide.orientation = simd_quatf(simd_float3x3(columns: (x, simd_cross(z, x), z)))
            let e = Float(orbit.eccentricity)
            guide.scale.z = sqrt(1 - e * e)
            guide.position = -radius * e * x
            system.addChild(guide)
        }

        func addMoon(_ moon: ModelEntity) {
            guard let earth = bodies[Planet.earth.id], let earthOrbit = earth.parent else { return }
            // Share Earth's orbital motion without inheriting its daily spin or scale.
            let plane = Entity()
            plane.position = earth.position
            plane.orientation = simd_quatf(angle: 5.15 * .pi / 180, axis: [1, 0, 0])
            earthOrbit.addChild(plane)
            plane.addChild(lunarPivot)
            moon.position = [0.98, 0, 0]
            // Keep the near side facing Earth as the pivot completes each revolution.
            moon.orientation = simd_quatf(angle: -.pi / 2, axis: [0, 1, 0])
            lunarPivot.addChild(moon)
            bodies[Planet.moon.id] = moon
        }

        // Metal advances plasma on its own clock. Avoid rebinding materials every frame.
        func setSolarMotion(_ enabled: Bool) {
            let flag: Float = enabled ? 1 : 0
            guard let sun = bodies["sun"], var material = sun.model?.materials.first as? CustomMaterial,
                material.custom.value.y != flag
            else { return }
            material.custom.value.y = flag
            sun.model?.materials = [material]
        }

        // A single display link drives orbits and labels. Pausing leaves positions intact.
        func advance(by delta: Float) {
            elapsedDays += Double(delta) * daysPerSecond
            lunarPivot.orientation = simd_quatf(angle: Float(elapsedDays / 27.32166 * 2 * .pi), axis: [0, 1, 0])
            for path in paths {
                path.center.position = sceneVector(path.orbit.position(afterDays: elapsedDays) * path.scale)
            }
            for spin in spins {
                let step = simd_quatf(angle: delta * 2 * .pi / spin.period, axis: [0, 1, 0])
                spin.body.orientation = simd_normalize(spin.body.orientation * step)
            }
        }
    }

    static func makeScene(date: Date = .now) -> Components {
        let scene = Components()
        let library = MTLCreateSystemDefaultDevice()?.makeDefaultLibrary()
        if let library,
            var sky = try? CustomMaterial(
                surfaceShader: .init(named: "orbitalStars", in: library), lightingModel: .unlit
            )
        {
            sky.faceCulling = .front
            scene.camera.addChild(ModelEntity(mesh: .generateSphere(radius: 1000), materials: [sky]))
        }

        let radii: [Float] = [0, 3.0, 4.5, 6.55, 9.1, 11.6, 14.8, 18.3, 21.5]
        let sizes: [Float] = [1.4, 0.22, 0.38, 0.42, 0.30, 0.90, 0.75, 0.60, 0.58]
        let orbits = PlanetOrbit.planets(daysSinceJ2000: AstroCore.julianDate(date) - 2_451_545)
        for planet in Planet.all {
            let i = min(max(planet.order, 0), radii.count - 1)
            let radius = radii[i]
            let body = makeBody(planet, size: sizes[i], library: library)
            if planet.kind == .star, let library,
                var corona = try? CustomMaterial(
                    surfaceShader: .init(named: "overviewCorona", in: library), lightingModel: .unlit)
            {
                corona.blending = .transparent(opacity: .init(floatLiteral: 1))
                body.addChild(ModelEntity(mesh: .generateSphere(radius: 2), materials: [corona]))
            }
            if !planet.rings.isEmpty, let library {
                do {
                    _ = try OrbitalRings.install(on: body, planet: planet, library: library, detailed: false)
                } catch {
                    print("Unable to load rings for \(planet.name): \(error)")
                }
            }
            scene.add(body, planet: planet, radius: radius, orbit: i == 0 ? nil : orbits[i - 1])
        }
        scene.addMoon(makeBody(.moon, size: 0.145, library: library))
        return scene
    }

    private static func makeBody(_ planet: Planet, size: Float, library: MTLLibrary?) -> ModelEntity {
        let body = ModelEntity(
            mesh: .generateSphere(radius: 1), materials: [overviewMaterial(planet, library: library)])
        body.name = planet.id
        body.scale = SIMD3(repeating: size)
        body.orientation = OrbitalRings.orientation(order: planet.order)
        // Only celestial bodies participate in hit testing.
        body.components.set(CollisionComponent(shapes: [.generateSphere(radius: 1)]))
        return body
    }

    // Lower-resolution maps bound memory while all bodies are visible.
    private static func overviewMaterial(_ planet: Planet, library: MTLLibrary?) -> any RealityKit.Material {
        let hex = planet.fallbackColorHex
        let color = UIColor(
            red: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
        guard let image = PlanetTextureStore.image(named: planet.textureName, maximumDimension: 1024)?.cgImage,
            let texture = try? TextureResource(image: image, options: .init(semantic: .color))
        else { return UnlitMaterial(color: color) }
        if let library,
            var material = try? CustomMaterial(
                surfaceShader: .init(named: "overviewBody", in: library), lightingModel: .unlit
            )
        {
            material.custom.texture = .init(texture)
            material.custom.value.x = Float(planet.order)
            return material
        }
        var fallback = UnlitMaterial()
        fallback.color.texture = .init(texture)
        return fallback
    }
}
