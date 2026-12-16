import Foundation

/// The current menu exposes reset only. The coordinator also handles programmatic camera actions.
enum PlanetViewAction: String, CaseIterable, Identifiable {
    case zoomIn, zoomOut, rotateLeft, rotateRight, rotateUp, rotateDown, reset

    static var allCases: [PlanetViewAction] { [.reset] }

    var id: String { rawValue }
    var title: String { "Reset view" }
    var symbol: String { "arrow.counterclockwise" }
}

struct PlanetViewRequest {
    let id = UUID()
    let action: PlanetViewAction
}
