import Foundation

// Keep the observation time and position fixed while the detail sheet is open.
struct SkyStarSelection: Identifiable {
    let star: SkyStar
    let position: AstroCore.Horizontal
    let date: Date
    var id: UUID { star.id }

    var displayName: String { star.displayName }
}
