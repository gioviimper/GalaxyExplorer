import SwiftUI

/// Reserve space for a display division only when it separates two usable panes.
struct DisplayDivision {
    let isVertical: Bool
    let firstPaneLength: CGFloat
    let spacing: CGFloat

    /// Keep a continuous canvas when the fold is inactive or outside the window.
    func canvasSize(in size: CGSize) -> CGSize {
        isVertical
            ? CGSize(width: firstPaneLength, height: size.height)
            : CGSize(width: size.width, height: firstPaneLength)
    }

    func controlsSize(in size: CGSize) -> CGSize {
        let start = firstPaneLength + spacing
        return isVertical
            ? CGSize(width: size.width - start, height: size.height)
            : CGSize(width: size.width, height: size.height - start)
    }

    init?(in geometry: GeometryProxy) {
        guard #available(iOS 27.1, *) else { return nil }
        let bounds = CGRect(origin: .zero, size: geometry.size)
        for region in geometry.reservedRegions(kind: .division) {
            let frame = region.frame
            let vertical = frame.height > frame.width
            let start = vertical ? frame.minX : frame.minY
            let end = vertical ? frame.maxX : frame.maxY
            let limit = vertical ? bounds.width : bounds.height
            guard frame.intersects(bounds), start > 0, end < limit else { continue }
            isVertical = vertical
            firstPaneLength = start
            spacing = end - start
            return
        }
        return nil
    }
}

/// Independent scroll areas keep long articles and images clear of an active fold.
struct DividedContent<First: View, Second: View>: View {
    let division: DisplayDivision
    @ViewBuilder let first: () -> First
    @ViewBuilder let second: () -> Second

    var body: some View {
        let layout =
            division.isVertical
            ? AnyLayout(HStackLayout(spacing: division.spacing))
            : AnyLayout(VStackLayout(spacing: division.spacing))
        layout {
            ScrollView { first().frame(maxWidth: .infinity, alignment: .leading).padding() }
                .frame(
                    width: division.isVertical ? division.firstPaneLength : nil,
                    height: division.isVertical ? nil : division.firstPaneLength)
            ScrollView { second().frame(maxWidth: .infinity, alignment: .leading).padding() }
        }
    }
}
