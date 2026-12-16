import SwiftUI
import WidgetKit

struct PlanetWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @Environment(\.dynamicTypeSize) private var typeSize
    let entry: PlanetWidgetEntry

    // Full-color artwork uses a dark sky; tinted and background-free widgets use system text.
    private var textColor: Color {
        renderingMode == .fullColor && showsBackground ? .white : .primary
    }

    var body: some View {
        Group {
            if family == .systemSmall { smallWidget } else { mediumWidget }
        }
        .foregroundStyle(textColor)
        .containerBackground(for: .widget) { WidgetStarfield() }
    }

    private var smallWidget: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(entry.planet.name).font(.headline)
                Spacer()
                Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.orange)
                    .accessibilityHidden(true)
            }
            PlanetWidgetGlobe(entry: entry).frame(maxWidth: .infinity, maxHeight: .infinity)
            Text("Explore \(entry.planet.name)")
                .font(.caption2)
                .foregroundStyle(textColor.opacity(0.85))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens Astron")
    }

    private var mediumWidget: some View {
        HStack(spacing: 16) {
            PlanetWidgetGlobe(entry: entry).frame(
                maxWidth: typeSize.isAccessibilitySize ? 72 : 110, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(entry.planet.name).font(.title2.weight(.semibold))
                    Spacer(minLength: 4)
                    Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.orange)
                        .accessibilityHidden(true)
                }
                // Larger text keeps the primary identity and action instead of squeezing every fact.
                if !typeSize.isAccessibilitySize {
                    fact("Gravity", entry.planet.gravity)
                    fact("Avg. temp.", entry.planet.temperature)
                }
                Text("Tap to explore")
                    .font(.caption2).foregroundStyle(textColor.opacity(0.85))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens Astron")
    }

    private func fact(_ label: LocalizedStringKey, _ value: String) -> some View {
        HStack(spacing: 6) {
            Text(label).foregroundStyle(textColor.opacity(0.85))
            Spacer(minLength: 2)
            Text(value).fontWeight(.medium)
        }
        .font(.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}
