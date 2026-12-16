import UIKit
import WidgetKit

/// Prepare the cached artwork once per entry, outside SwiftUI's layout passes.
struct PlanetWidgetEntry: TimelineEntry {
    let date: Date
    let planet: WidgetPlanet
    let artwork: UIImage

    init(date: Date, planet: WidgetPlanet) {
        self.date = date
        self.planet = planet
        artwork = PlanetWidgetArtwork.image(for: planet)
    }

    static let sample = PlanetWidgetEntry(date: .now, planet: .mars)
}
