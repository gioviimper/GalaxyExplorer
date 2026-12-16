import Foundation
import Observation

// SwiftUI owns loading; the coordinator only receives already decoded card values.
@MainActor
@Observable
final class PlanetContentViewModel {
    private(set) var cards: [PlanetCardContent] = []
    private(set) var isLoading = false
    private(set) var status: String?
    // Internal bookkeeping does not drive the interface.
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var pool: [PlanetCardContent] = []
    @ObservationIgnored private var nextIndex = 0
    @ObservationIgnored private var planetID = ""
    private let service: NASAPlanetContentService

    init(service: NASAPlanetContentService = .shared) {
        self.service = service
    }

    // Reuse downloaded metadata. Gestures never trigger a network request.
    func showNextCards() {
        guard pool.count > PlanetCardContent.slotCount else { return }
        showBatch()
    }

    private func accept(_ snapshot: PlanetContentSnapshot) {
        guard pool != snapshot.cards else { return }
        pool = snapshot.cards
        nextIndex = 0
        showBatch()
    }

    private func showBatch() {
        guard !pool.isEmpty else { return }
        cards = PlanetCardContent.emptySlots(for: planetID).enumerated().map { index, slot in
            guard index < pool.count else { return slot }
            var item = pool[(nextIndex + index) % pool.count]
            item = PlanetCardContent(
                id: slot.id, nasaID: item.nasaID, title: item.title,
                summary: item.summary, detail: item.detail, imageURL: item.imageURL,
                sourceURL: item.sourceURL, credit: item.credit)
            return item
        }
        nextIndex = (nextIndex + min(pool.count, PlanetCardContent.slotCount)) % pool.count
    }

    func load(for planet: Planet) async {
        let generation = UUID()
        self.generation = generation
        let term: String = switch planet.kind {
        case .moon: "Moon lunar surface"
        case .star: "Sun solar"
        case .planet: planet.id == "mars" ? "Mars surface" : "\(planet.name) planet"
        }
        let query = PlanetContentQuery(planetID: planet.id, searchTerm: term)
        if planetID != planet.id {
            planetID = planet.id
            pool = []
            nextIndex = 0
            cards = PlanetCardContent.emptySlots(for: planet.id)
        }
        isLoading = true
        status = nil
        do {
            let snapshot = try await service.refreshIfNeeded(for: query)
            guard !Task.isCancelled, self.generation == generation else { return }
            accept(snapshot)
            isLoading = false
        } catch {
            guard !Task.isCancelled, self.generation == generation else { return }
            isLoading = false
            status =
                cards.contains(where: { $0.title != nil })
                ? "NASA could not refresh this content. Please try again."
                : "NASA content is unavailable. You can still explore the planet."
        }
    }
}
