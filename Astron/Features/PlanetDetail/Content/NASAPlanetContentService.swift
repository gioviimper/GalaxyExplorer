import Foundation

// Keep network requests out of RealityKit callbacks; share requests already in flight.
actor NASAPlanetContentService {
    static let shared = NASAPlanetContentService()
    private let session: URLSession
    private var inFlight: [String: Task<PlanetContentSnapshot, Error>] = [:]

    init(session: URLSession = .shared) {
        self.session = session
    }

    func refreshIfNeeded(for query: PlanetContentQuery) async throws
        -> PlanetContentSnapshot
    {
        if let running = inFlight[query.planetID] { return try await running.value }
        let task = Task { try await fetch(query) }
        inFlight[query.planetID] = task
        defer { inFlight[query.planetID] = nil }
        return try await task.value
    }

    private func fetch(_ query: PlanetContentQuery) async throws -> PlanetContentSnapshot {
        // The Moon has a dedicated explorer outside the heliocentric catalog.
        guard
            ["sun", "mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune", "moon"]
                .contains(query.planetID)
        else { throw URLError(.badURL) }
        guard var components = URLComponents(string: "https://images-api.nasa.gov/search") else {
            throw URLError(.badURL)
        }
        components.queryItems = [
            URLQueryItem(name: "q", value: query.searchTerm),
            URLQueryItem(name: "media_type", value: "image"), URLQueryItem(name: "page_size", value: "60"),
        ]
        guard let url = components.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.timeoutInterval = 15
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200,
            data.count <= 5_000_000
        else { throw URLError(.badServerResponse) }
        let cards = try NASAPlanetContentMapper.cards(from: data, planetID: query.planetID)
        guard cards.contains(where: { $0.nasaID != nil }) else { throw URLError(.zeroByteResource) }
        return PlanetContentSnapshot(
            version: 2, planetID: query.planetID, fetchedAt: .now, cards: cards)
    }
}
