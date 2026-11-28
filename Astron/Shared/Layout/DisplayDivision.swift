import SwiftUI

struct DisplayDivision {
    let isVertical: Bool
    let firstPaneLength: CGFloat
    let spacing: CGFloat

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
