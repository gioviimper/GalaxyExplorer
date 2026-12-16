import CoreGraphics
import simd

/// Stereographic projection of local East-North-Up vectors for a camera
/// looking at (centerAz, centerAlt), both in radians.
struct SkyProjection {
    let centerAz: Double
    let centerAlt: Double
    let fovDeg: Double
    let size: CGSize

    private var forward: SIMD3<Double> {
        SIMD3(cos(centerAlt) * sin(centerAz), cos(centerAlt) * cos(centerAz), sin(centerAlt))
    }
    private var right: SIMD3<Double> { SIMD3(cos(centerAz), -sin(centerAz), 0) }
    private var up: SIMD3<Double> { simd_cross(right, forward) }

    /// Reject directions near the projection singularity opposite the camera.
    func project(_ v: SIMD3<Double>) -> CGPoint? {
        let x = simd_dot(v, right)
        let y = simd_dot(v, up)
        let z = simd_dot(v, forward)
        if z < -0.95 { return nil }

        let k = 2.0 / (1.0 + z)  // stereographic
        let halfFov = fovDeg * .pi / 180 / 2
        let edge = 2 * tan(halfFov / 2)  // projected radius at the fov edge
        let pxPerUnit = (min(size.width, size.height) / 2) / edge

        return CGPoint(
            x: size.width / 2 + CGFloat(k * x * pxPerUnit),
            y: size.height / 2 - CGFloat(k * y * pxPerUnit))
    }
}
