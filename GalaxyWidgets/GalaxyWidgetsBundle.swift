import SwiftUI
import WidgetKit

// Register the planet widget; the shooting star widget has been removed.
@main
struct GalaxyWidgetsBundle: WidgetBundle {
    var body: some Widget {
        PlanetExplorerWidget()
    }
}
