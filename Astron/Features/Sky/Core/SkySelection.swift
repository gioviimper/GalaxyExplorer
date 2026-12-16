import CoreGraphics
import Foundation

/// Capture the coordinates at tap time so changing the clock cannot alter an open detail.
struct SkyBodyDestination: Hashable {
    let planet: Planet
    let observation: String
}

enum SkySelection {
    case body(SkyBodyDestination)
    case star(SkyStarSelection)
    case deepSky(String)
}

extension SkyScene {
    // Test solar system markers first, then diffuse objects and catalog stars.
    func selection(at point: CGPoint, atmosphere: Bool) -> SkySelection? {
        if let item = nearest(in: bodies, to: point), let planet = item.body {
            var observation = coordinates(of: item)
            if planet.kind == .moon {
                observation += " · \(Int((phase * 100).rounded()))% illuminated"
            }
            return .body(SkyBodyDestination(planet: planet, observation: observation))
        }
        guard !atmosphere || sun.z < 0 else { return nil }
        if let item = nearest(in: Self.nebulae, to: point) {
            return .deepSky("\(item.name)\n\(coordinates(of: item))")
        }
        guard let star = nearest(in: Self.stars, to: point) else { return nil }
        return .star(SkyStarSelection(star: star, position: position(star), date: date))
    }

    private func coordinates(of item: SkyStar) -> String {
        let h = position(item)
        return "Alt \(Int(h.alt * 180 / .pi))° · Az \(Int(h.az * 180 / .pi))°"
    }

    private func nearest(in items: [SkyStar], to point: CGPoint) -> SkyStar? {
        let bounds = CGRect(origin: .zero, size: projection.size)
        var nearest: SkyStar?
        var distance = 22.0
        for item in items {
            let h = position(item)
            guard h.alt > 0, let p = projection.project(h.enu), bounds.contains(p) else { continue }
            let delta = hypot(p.x - point.x, p.y - point.y)
            if delta < distance {
                nearest = item
                distance = delta
            }
        }
        return nearest
    }
}
