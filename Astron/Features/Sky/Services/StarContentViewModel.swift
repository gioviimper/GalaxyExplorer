import Foundation
import Observation

/// Track media and classification separately so one failed request does not hide the other.
@MainActor
@Observable
final class StarContentViewModel {
    private(set) var cards: [PlanetCardContent] = []
    private(set) var science: StarScience?
    private(set) var mediaLoading = false
    private(set) var scienceLoading = false
    private(set) var mediaMessage: String?
    private(set) var scienceMessage: String?
    private(set) var scienceFetchedAt: Date?
    private let service: StarContentService

    init(service: StarContentService = .shared) { self.service = service }

    func loadMedia(name: String) async {
        guard !name.isEmpty else {
            mediaMessage = "No NASA images are available for this unnamed star."
            return
        }
        mediaLoading = true
        mediaMessage = nil
        defer { mediaLoading = false }
        do {
            let result = try await service.media(name: name)
            guard !Task.isCancelled else { return }
            cards = result.cards
            if cards.isEmpty { mediaMessage = "No matching NASA images are available for this star." }
        } catch {
            guard !Task.isCancelled else { return }
            mediaMessage =
                cards.isEmpty
                ? "NASA content is unavailable. Pull down to try again."
                : "NASA could not refresh this content. Pull down to try again."
        }
    }

    func loadScience(identifier: String?) async {
        guard let identifier, !identifier.isEmpty else {
            scienceMessage = "No catalog identifier is available for this star."
            return
        }
        scienceLoading = true
        scienceMessage = nil
        defer { scienceLoading = false }
        do {
            let result = try await service.science(identifier: identifier)
            guard !Task.isCancelled else { return }
            science = result.science
            scienceFetchedAt = result.fetchedAt
            if science == nil { scienceMessage = "No matching SIMBAD classification is available." }
        } catch {
            guard !Task.isCancelled else { return }
            scienceMessage =
                science == nil
                ? "Star data is unavailable. Pull down to try again."
                : "SIMBAD could not refresh this data. Pull down to try again."
        }
    }
}
