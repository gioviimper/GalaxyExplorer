import SwiftUI
import WidgetKit

/// Layer Saturn's ring halves around the cached disk to preserve depth.
struct PlanetWidgetGlobe: View {
    let entry: PlanetWidgetEntry

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let hasRings = entry.planet == .saturn
            ZStack {
                if hasRings {
                    ring(from: 0.5, to: 1, side: side)
                }
                Image(uiImage: entry.artwork)
                    .resizable()
                    .widgetAccentedRenderingMode(.fullColor)
                    .scaledToFit()
                    .frame(width: side * (hasRings ? 0.57 : 1), height: side * (hasRings ? 0.57 : 1))
                if hasRings {
                    ring(from: 0, to: 0.5, side: side)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .accessibilityHidden(true)
    }

    private func ring(from start: CGFloat, to end: CGFloat, side: CGFloat) -> some View {
        Ellipse().trim(from: start, to: end)
            .stroke(Color(red: 0.78, green: 0.72, blue: 0.58), lineWidth: side * 0.065)
            .frame(width: side * 0.88, height: side * 0.28)
            .rotationEffect(.degrees(-20))
    }
}
