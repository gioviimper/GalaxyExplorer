import Metal
import RealityKit
import UIKit

@MainActor
enum OrbitalRings {
    // Presentation angles distinguish each ring plane and leave the disk readable.
    // These are viewing choices, not an ephemeris for a particular date.
    static func orientation(order: Int) -> simd_quatf {
        let angles: (elevation: Float, roll: Float)
        switch order {
        // The lunar mosaic centers the near side at longitude zero.
        case 9: return simd_quatf(angle: 0, axis: [0, 1, 0])
        case 5: angles = (7, -4)
        case 6: angles = (19, -20)
        case 7: angles = (12, 76)
        case 8: angles = (14, -25)
        default: angles = (0, 0)
        }
        let roll = simd_quatf(angle: angles.roll * .pi / 180, axis: [0, 0, 1])
        let elevation = simd_quatf(angle: angles.elevation * .pi / 180, axis: [1, 0, 0])
        return roll * elevation * simd_quatf(angle: -.pi / 2, axis: [0, 1, 0])
    }

    // Each annulus is one double-sided mesh. The overview reuses this for orbit paths.
    static func annulus(inner: Float, outer: Float) throws -> MeshResource {
        let steps = 192
        var points: [SIMD3<Float>] = []
        var triangles: [UInt32] = []
        for i in 0..<steps {
            let angle = Float(i) * 2 * .pi / Float(steps)
            let direction = SIMD3<Float>(cos(angle), 0, sin(angle))
            points += [direction * inner, direction * outer]
            let a = UInt32(i * 2)
            let b = UInt32((i + 1) % steps * 2)
            triangles += [a, b, a + 1, b, b + 1, a + 1]
        }
        var mesh = MeshDescriptor()
        mesh.positions = .init(points)
        mesh.primitives = .triangles(triangles)
        return try .generate(from: [mesh])
    }

    // Only the detail view needs individually modeled fragments.
    static func install(on globe: Entity, planet: Planet, library: MTLLibrary, detailed: Bool) throws
        -> [(entity: Entity, period: Float)]
    {
        var fragments: [(Entity, Float)] = []
        var seed: UInt64 = 72641
        for band in planet.rings {
            let mesh = try annulus(inner: Float(band.innerRadius), outer: Float(band.outerRadius))
            var material = try CustomMaterial(
                surfaceShader: .init(named: "orbitalRing", in: library), lightingModel: .unlit)
            material.faceCulling = .none
            material.blending = .transparent(opacity: .init(floatLiteral: 1))
            let hex = band.colorHex
            let rgb = SIMD3<Float>(Float(hex >> 16), Float((hex >> 8) & 255), Float(hex & 255)) / 255
            // Encode the radial bounds separately from the color so Metal can
            // feather the edges and shade each band at its own physical radius.
            material.baseColor.tint = UIColor(
                red: CGFloat(rgb.x), green: CGFloat(rgb.y),
                blue: CGFloat(rgb.z), alpha: 1)
            material.custom.value = [
                Float(band.innerRadius), Float(band.outerRadius),
                Float(band.opacity), Float(planet.order),
            ]
            globe.addChild(ModelEntity(mesh: mesh, materials: [material]))
            guard detailed else { continue }

            // Batch hundreds of fragments per lane. Kepler's radius-to-period
            // relationship makes the inner lanes overtake the outer lanes.
            let saturn = planet.id == "saturn"
            let lanes = saturn ? 3 : 1
            let inner = Float(band.innerRadius)
            let width = Float(band.outerRadius - band.innerRadius) / Float(lanes)
            var rock = try CustomMaterial(
                surfaceShader: .init(named: "orbitalFragment", in: library), lightingModel: .unlit)
            rock.custom.value = material.custom.value
            for lane in 0..<lanes {
                let start = inner + Float(lane) * width
                let data = PlanetRingDetail.fragmentData(
                    inner: start, outer: start + width, count: saturn ? 330 : 290,
                    scale: saturn ? 0.42 : (planet.id == "jupiter" ? 0.16 : 0.21), seed: &seed)
                var descriptor = MeshDescriptor()
                descriptor.positions = .init(data.vertices)
                descriptor.normals = .init(data.normals)
                descriptor.primitives = .triangles(data.vertices.indices.map { UInt32($0) })
                let particles = ModelEntity(mesh: try .generate(from: [descriptor]), materials: [rock])
                globe.addChild(particles)
                let period: Float = 28 * pow(start + width * 0.5, 1.5)
                fragments.append((particles, period))
            }
        }
        return fragments
    }
}
