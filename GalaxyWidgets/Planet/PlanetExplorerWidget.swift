import AppIntents
import SwiftUI
import WidgetKit

struct PlanetExplorerWidget: Widget {
    // Keep the installed WidgetKit identity stable across source renames.
    let kind = "MarsWidgets"
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind, intent: PlanetWidgetConfiguration.self, provider: PlanetWidgetTimelineProvider()
        ) { entry in
            PlanetWidgetView(entry: entry)
        }
        .configurationDisplayName("Planet Explorer")
        .description(
            "Choose any of the eight planets and see its reference facts. Tap to open Astron."
        )
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview("Small", as: .systemSmall) { PlanetExplorerWidget() } timeline: { PlanetWidgetEntry.sample }
#Preview("Medium", as: .systemMedium) { PlanetExplorerWidget() } timeline: { PlanetWidgetEntry.sample }
