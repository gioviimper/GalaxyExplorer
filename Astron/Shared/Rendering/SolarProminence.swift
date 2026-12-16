import RealityKit
import UIKit
import simd

// The RealityKit mesh bends each filament while keeping its ends on the Sun.
enum SolarProminence {
    // The bright core and translucent sheath share a path and animate together.
    @MainActor static func makeLoop() throws -> Entity {
        let entity = Entity()
        let height = Float.random(in: 0.11...0.22)
        let lean = Float.random(in: -0.055...0.055)
        let path = (0...40).map { arcPoint(Float($0) / 40, height: height, lean: lean) }
        for core in [true, false] {
            let mesh = filamentMesh(path, radius: core ? 0.0035 : 0.012)
            var descriptor = MeshDescriptor()
            descriptor.positions = MeshBuffers.Positions(mesh.vertices)
            descriptor.primitives = .triangles(mesh.indices)
            var material = UnlitMaterial(color: core ? .systemYellow : .orange)
            if !core { material.blending = .transparent(opacity: 0.24) }
            entity.addChild(ModelEntity(mesh: try .generate(from: [descriptor]), materials: [material]))
        }
        return entity
    }

    private static func arcPoint(_ fraction: Float, height: Float, lean: Float) -> SIMD3<Float> {
        let angle = fraction * .pi
        let arch = sin(angle)
        return SIMD3<Float>(
            -0.13 * cos(angle) + lean * arch,
            height * arch * (1 + 0.14 * cos(angle)),
            0.025 * sin(2 * angle) * arch
        )
    }

    private static func filamentMesh(_ path: [SIMD3<Float>], radius: Float)
        -> (vertices: [SIMD3<Float>], indices: [UInt32])
    {
        let sides = 8
        var vertices: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        // Sweep a small circular cross section along the curve. The loop lies
        // close to the XY plane, so its tangent never parallels the Z axis.
        for (index, point) in path.enumerated() {
            let previous = path[max(0, index - 1)]
            let next = path[min(path.count - 1, index + 1)]
            let tangent = simd_normalize(next - previous)
            let across = simd_normalize(simd_cross(tangent, SIMD3<Float>(0, 0, 1)))
            let depth = simd_cross(tangent, across)
            for side in 0..<sides {
                let angle = Float(side) * 2 * .pi / Float(sides)
                let offset = across * cos(angle) + depth * sin(angle)
                vertices.append(point + radius * offset)
                guard index > 0 else { continue }

                // Join adjacent rings and close the final edge without overlap.
                let a = UInt32((index - 1) * sides + side)
                let b = UInt32((index - 1) * sides + (side + 1) % sides)
                let c = a + UInt32(sides)
                let d = b + UInt32(sides)
                indices.append(contentsOf: [a, b, c, b, d, c])
            }
        }

        return (vertices, indices)
    }
}
