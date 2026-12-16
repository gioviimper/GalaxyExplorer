import CoreGraphics
import simd

extension OrbitalRenderer {
    // Keep projection tied to the last completed frame, even when another
    // gesture arrives while the GPU is still drawing it.
    struct Pose {
        let eye: SIMD3<Float>
        let facing: simd_quatf
        let rotation: simd_quatf
        let size: CGSize
        let focalLength: Float

        func direction(at point: CGPoint) -> SIMD3<Float> {
            let local = SIMD3<Float>(
                Float(point.x - size.width / 2),
                Float(size.height / 2 - point.y), -focalLength)
            return facing.act(simd_normalize(local))
        }

        func project(_ world: SIMD3<Float>) -> CGPoint? {
            let local = facing.inverse.act(world - eye)
            guard local.z < 0 else { return nil }
            let scale = focalLength / -local.z
            return CGPoint(
                x: size.width / 2 + CGFloat(local.x * scale),
                y: size.height / 2 - CGFloat(local.y * scale))
        }
    }
}
