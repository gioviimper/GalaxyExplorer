import SwiftUI
import WidgetKit

// Register the configurable planet widget in both supported Home Screen sizes.
@main
struct GalaxyWidgetsBundle: WidgetBundle {
    var body: some Widget {
        PlanetExplorerWidget()
    }
}
