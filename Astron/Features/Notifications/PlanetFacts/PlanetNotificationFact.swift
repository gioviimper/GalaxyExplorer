import Foundation

struct PlanetNotificationFact {
    let planet: Planet
    let text: String
    var title: String { "A little discovery · \(planet.name) ✨" }

    // Use the same reference values as PlanetFactsView, interleaving bodies
    // before repeating a topic. Updating the catalog also updates reminders.
    static let all: [PlanetNotificationFact] = (0..<3).flatMap { topic in
        Planet.all.map { planet in
            let text: String
            var title: String { "A little discovery · \(planet.name) ✨" }
            switch topic {
            case 0:
                text =
                    "The pull of \(planet.name) 🪐 Its reference gravity is \(planet.gravity). Discover more with Astron."
            case 1:
                let label = planet.kind == .star ? "surface temperature" : "average temperature"
                let context =
                    ["jupiter", "saturn", "uranus", "neptune"].contains(planet.id)
                    ? " Atmospheric reference value." : ""
                text =
                    "A journey to \(planet.name) ✨ Its \(label) is \(planet.temperature).\(context) Take a closer look in Astron."
            default:
                text =
                    "\(planet.name), up close 🪐 \(planet.composition). Open Astron, rotate this world and discover its NASA images."
            }
            return PlanetNotificationFact(planet: planet, text: text)
        }
    }
}
