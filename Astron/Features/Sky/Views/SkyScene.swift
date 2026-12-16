import SwiftUI
import simd

/// One observer and one timestamp for the background, markers and hit testing.
struct SkyScene {
    let date: Date
    let latitude: Double
    let lst: Double
    let projection: SkyProjection
    let bodies: [SkyStar]
    static let stars = CatalogLoader.loadStars()
    static let nebulae = [
        SkyStar(name: "Andromeda Galaxy", raDeg: 10.685, decDeg: 41.269, mag: 3.44),
        SkyStar(name: "Orion Nebula", raDeg: 83.822, decDeg: -5.391, mag: 4),
        SkyStar(name: "Lagoon Nebula", raDeg: 270.925, decDeg: -24.38, mag: 6),
    ]

    // Hipparcos B−V indices from HYG v4.1. Missing measurements stay neutral.
    static let colors: [Int: Double] = {
        guard let url = Bundle.main.url(forResource: "StarColors", withExtension: "csv"),
            let data = try? String(contentsOf: url, encoding: .utf8)
        else { return [:] }
        var values: [Int: Double] = [:]
        for line in data.split(separator: "\n") {
            let pair = line.split(separator: ",")
            if pair.count == 2, let hip = Int(pair[0]) { values[hip] = Double(pair[1]) }
        }
        return values
    }()

    func position(_ star: SkyStar) -> AstroCore.Horizontal {
        AstroCore.horizontal(raDeg: star.raDeg, decDeg: star.decDeg, latDeg: latitude, lstDeg: lst)
    }

    var sun: SIMD3<Double> { position(bodies[0]).enu }
    var moon: SIMD3<Double> { position(bodies[bodies.count - 1]).enu }
    var phase: Double { (1 - simd_dot(sun, moon)) / 2 }

    private static let skyImage = Image(uiImage: UIImage(named: "CelestialPanorama.jpg") ?? UIImage())

    func sky(atmosphere: Bool, panorama: Bool) -> Shader {
        let size = projection.size
        let scale = 2 * tan(projection.fovDeg * .pi / 720) / min(size.width, size.height)
        return ShaderLibrary.celestialSky(
            .float4(Float(size.width), Float(size.height), Float(scale), Float(projection.centerAz)),
            .float4(
                Float(projection.centerAlt), Float(latitude * .pi / 180), Float(lst * .pi / 180),
                panorama ? 1 : 0),
            .float4(Float(sun.x), Float(sun.y), Float(sun.z), atmosphere ? 1 : 0),
            .float4(Float(moon.x), Float(moon.y), Float(moon.z), moon.z > 0 ? Float(phase) : 0),
            .image(Self.skyImage))
    }

    func render(_ ctx: inout GraphicsContext, labels: Bool, lines: Bool, atmosphere: Bool, animate: Bool) {
        let bounds = CGRect(origin: .zero, size: projection.size).insetBy(dx: -12, dy: -12)
        let visibility = atmosphere ? min(1, max(0, -sun.z * 6)) : 1
        let time = animate ? date.timeIntervalSinceReferenceDate : 0
        var points: [Int: CGPoint] = [:]
        func disc(_ p: CGPoint, _ r: Double) -> Path {
            Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
        }
        func glow(_ p: CGPoint, _ r: Double, _ color: Color) {
            ctx.fill(
                disc(p, r),
                with: .radialGradient(
                    Gradient(colors: [color, .clear]), center: p, startRadius: 0, endRadius: r))
        }
        if visibility > 0 {
            for star in Self.stars {
                let h = position(star)
                guard h.alt > 0, let p = projection.project(h.enu) else { continue }
                if lines, let hip = star.hip { points[hip] = p }
                guard bounds.contains(p) else { continue }
                let index = Self.colors[star.hip ?? 0] ?? 0.5
                let color: Color =
                    index < 0.15
                    ? Color(red: 0.73, green: 0.84, blue: 1)
                    : (index > 0.9 ? Color(red: 1, green: 0.76, blue: 0.53) : .white)
                let r = max(0.48, 1.9 - star.mag * 0.23)
                let scintillation = animate ? sin(time * 3 + star.raDeg) * 0.13 * exp(-2 * h.alt) : 0
                let alpha = min(1, max(0.12, 1.25 - star.mag * 0.15) + scintillation) * visibility
                if star.mag < 2.4 { glow(p, r * 4, color.opacity(alpha * 0.38)) }
                ctx.fill(disc(p, r), with: .color(color.opacity(alpha)))
                if labels, !star.name.isEmpty, star.mag < 1.8 {
                    ctx.draw(
                        Text(star.name).font(.caption2).foregroundStyle(.white.opacity(0.7 * visibility)),
                        at: CGPoint(x: p.x + 6, y: p.y), anchor: .leading)
                }
            }
            if lines {
                // HIP chains for the Big Dipper, Cassiopeia, Orion, Cygnus and Lyra.
                for chain in [
                    [54061, 53910, 58001, 59774, 54061], [59774, 62956, 65378, 67301],
                    [746, 3179, 4427, 6686, 8886], [27989, 25336, 25930, 26311, 26727, 27989],
                    [25930, 24436, 27366, 26727], [102098, 100453, 95947], [94779, 100453, 104732],
                    [91262, 91971, 92420, 93194, 92791, 91971],
                ] {
                    for (a, b) in zip(chain, chain.dropFirst()) {
                        guard let start = points[a], let end = points[b] else { continue }
                        var path = Path()
                        path.move(to: start)
                        path.addLine(to: end)
                        ctx.stroke(
                            path,
                            with: .color(.cyan.opacity(visibility * min(0.32, projection.fovDeg / 180))),
                            lineWidth: 0.75)
                    }
                }
            }
            for item in Self.nebulae where position(item).alt > 0 {
                guard let p = projection.project(position(item).enu), bounds.contains(p) else { continue }
                glow(p, min(60, 800 / projection.fovDeg), .purple.opacity(0.32 * visibility))
                if labels && projection.fovDeg < 55 {
                    ctx.draw(Text(item.name).font(.caption2), at: CGPoint(x: p.x, y: p.y + 18))
                }
            }
        }
        for item in bodies {
            let h = position(item)
            guard h.alt > 0, let p = projection.project(h.enu), bounds.contains(p) else { continue }
            let lunar = item.name == "Moon"
            let solar = item.name == "Sun"
            let r =
                lunar || solar
                ? max(9, projection.size.width * 0.26 / projection.fovDeg)
                : min(10, 3 + 35 / projection.fovDeg)
            let color: Color = solar ? .yellow : (item.name == "Mars" ? .orange : .white)
            if lunar {
                ctx.fill(disc(p, r), with: .color(Color(white: 0.13)))
                // Project the terminator ellipse along the local direction to the Sun.
                let tangent = projection.project(simd_normalize(moon + 0.001 * sun)) ?? p
                var layer = ctx
                layer.translateBy(x: p.x, y: p.y)
                layer.rotate(by: .radians(atan2(tangent.y - p.y, tangent.x - p.x)))
                var lit = Path()
                lit.addArc(
                    center: .zero, radius: r, startAngle: .degrees(-90), endAngle: .degrees(90),
                    clockwise: false)
                for k in 0...40 {
                    let angle = Double(k) * Double.pi / 40
                    lit.addLine(to: CGPoint(x: r * sin(angle) * (1 - 2 * phase), y: r * cos(angle)))
                }
                layer.fill(lit, with: .color(.white))
            } else {
                glow(p, r * 3, color.opacity(0.42))
                ctx.fill(disc(p, r), with: .color(color))
            }
            if labels {
                ctx.draw(
                    Text(item.name).font(.caption.bold()).foregroundStyle(.white),
                    at: CGPoint(x: p.x, y: p.y + r + 10))
            }
        }
        for (i, label) in ["N", "NE", "E", "SE", "S", "SW", "W", "NW"].enumerated() {
            let a = Double(i) * Double.pi / 4
            if let p = projection.project([sin(a), cos(a), 0]) {
                ctx.draw(Text(label).font(.footnote.bold()).foregroundStyle(.orange), at: p)
            }
        }
    }
}
