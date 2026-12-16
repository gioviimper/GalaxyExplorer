import WidgetKit

struct PlanetWidgetTimelineProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PlanetWidgetEntry { .sample }

    func snapshot(for configuration: PlanetWidgetConfiguration, in context: Context) async
        -> PlanetWidgetEntry
    {
        PlanetWidgetEntry(date: .now, planet: configuration.planet)
    }

    func timeline(for configuration: PlanetWidgetConfiguration, in context: Context) async -> Timeline<
        PlanetWidgetEntry
    > {
        // Reference facts stay local; a static timeline avoids unnecessary refreshes.
        let entry = await snapshot(for: configuration, in: context)
        return Timeline(entries: [entry], policy: .never)
    }
}
