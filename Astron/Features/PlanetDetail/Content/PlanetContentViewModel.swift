import Combine
import Foundation

// SwiftUI owns loading; the coordinator only receives already decoded card values.
@MainActor
final class PlanetContentViewModel: ObservableObject {
    @Published private(set) var cards: [PlanetCardContent] = []
    @Published private(set) var isLoading = false
    @Published private(set) var status: String?
    private var generation = UUID()
    private var pool: [PlanetCardContent] = []
    private var nextIndex = 0
    private var planetID = ""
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

    func load(for planet: Planet, force: Bool = false) async {
        let generation = UUID()
        self.generation = generation
        let query = PlanetContentQuery(
            planetID: planet.id,
            searchTerm: planet.id == "mars"
                ? "Mars surface" : (planet.kind == .star ? "Sun solar" : "\(planet.name) planet"))
        if planetID != planet.id {
            planetID = planet.id
            pool = []
            nextIndex = 0
            cards = PlanetCardContent.emptySlots(for: planet.id)
        }
        isLoading = true
        status = nil
        if let cached = await service.cached(for: query) {
            guard !Task.isCancelled, self.generation == generation else { return }
            accept(cached)
        }
        do {
            let snapshot = try await service.refreshIfNeeded(for: query, force: force)
            guard !Task.isCancelled, self.generation == generation else { return }
            accept(snapshot)
            isLoading = false
        } catch {
            guard !Task.isCancelled, self.generation == generation else { return }
            isLoading = false
            status =
                cards.contains(where: { $0.title != nil })
                ? "Showing saved NASA content. The latest update is unavailable."
                : "NASA content is unavailable. You can still explore the planet."
        }
    }
}
