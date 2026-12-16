import simd

// A seeded mesh keeps the distribution stable when the same ring is reopened.
// Sizes are exaggerated so ice and dust remain distinguishable on a phone.
enum PlanetRingDetail {
    private static let phi: Float = 1.618034
    private static let corners: [SIMD3<Float>] = [
        [-1, phi, 0], [1, phi, 0], [-1, -phi, 0], [1, -phi, 0],
        [0, -1, phi], [0, 1, phi], [0, -1, -phi], [0, 1, -phi],
        [phi, 0, -1], [phi, 0, 1], [-phi, 0, -1], [-phi, 0, 1],
    ]
    private static let faces = [
        (0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11),
        (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
        (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9),
        (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1),
    ]

    static func fragmentData(inner: Float, outer: Float, count: Int, scale: Float, seed: inout UInt64)
        -> (vertices: [SIMD3<Float>], normals: [SIMD3<Float>])
    {
        var vertices: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        vertices.reserveCapacity(count * 60)
        normals.reserveCapacity(count * 60)
        for index in 0..<count {
            // Jitter one sample per angular interval to avoid empty sectors.
            let angle = (Float(index) + random(&seed)) * 2 * .pi / Float(count)
            let radius = sqrt(inner * inner + random(&seed) * (outer * outer - inner * inner))
            let height = (random(&seed) - 0.5) * 0.036 * scale
            let center = SIMD3<Float>(radius * cos(angle), height, radius * sin(angle))
            let size = (0.004 + 0.033 * pow(random(&seed), 3.6)) * scale
            let stretch = SIMD3<Float>(1, 0.53 + random(&seed) * 0.45, 0.65 + random(&seed) * 0.55)
            let axis = simd_normalize(SIMD3<Float>(random(&seed), random(&seed), 0.1 + random(&seed)))
            let spin = simd_quatf(angle: random(&seed) * 2 * .pi, axis: axis)
            // Share the displaced corners across adjacent faces to avoid cracks.
            let points = corners.map { corner in
                let displacement = size * (0.74 + random(&seed) * 0.49)
                return spin.act(simd_normalize(corner) * stretch * displacement)
            }
            // Subdivide only visible boulders. Edge midpoints depend on both
            // endpoints, so adjacent facets always meet at precisely the same rock ridge.
            func ridge(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> {
                let mid = (a + b) * 0.5
                let variation = sin(simd_dot(mid / size, SIMD3<Float>(19, 47, 33)))
                return mid * (1.11 + 0.13 * variation)
            }
            func facet(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) {
                let normal = simd_normalize(simd_cross(b - a, c - a))
                vertices.append(center + a)
                vertices.append(center + b)
                vertices.append(center + c)
                for corner in [a, b, c] {
                    normals.append(simd_normalize(normal + 0.72 * simd_normalize(corner)))
                }
            }
            for (i, j, k) in faces {
                let a = points[i], b = points[j], c = points[k]
                if size > 0.014 {
                    let ab = ridge(a, b), bc = ridge(b, c), ca = ridge(c, a)
                    facet(a, ab, ca)
                    facet(ab, b, bc)
                    facet(ca, bc, c)
                    facet(ab, bc, ca)
                } else {
                    facet(a, b, c)
                }
            }
        }
        return (vertices, normals)
    }

    private static func random(_ seed: inout UInt64) -> Float {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Float((seed >> 40) & 0xFFFFFF) / Float(0x1000000)
    }
}
