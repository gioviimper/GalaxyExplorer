import CryptoKit
import Foundation

nonisolated struct StarMediaSnapshot: Codable, Sendable {
    let key: String
    let fetchedAt: Date
    let cards: [PlanetCardContent]
}

nonisolated struct StarScienceSnapshot: Codable, Sendable {
    let key: String
    let fetchedAt: Date
    let science: StarScience?
}

/// Fetches NASA media and SIMBAD catalog data independently for the selected star.
actor StarContentService {
    static let shared = StarContentService()
    private let session: URLSession
    init(session: URLSession = .shared) {
        self.session = session
    }

    nonisolated static func key(_ name: String) -> String {
        SHA256.hash(data: Data(name.lowercased().utf8)).map { String(format: "%02x", $0) }.joined()
    }

    func media(name: String) async throws -> StarMediaSnapshot {
        let key = Self.key(name)
        guard var url = URLComponents(string: "https://images-api.nasa.gov/search") else {
            throw URLError(.badURL)
        }
        url.queryItems = [
            URLQueryItem(name: "q", value: name + " star"),
            URLQueryItem(name: "media_type", value: "image"),
            URLQueryItem(name: "page_size", value: "60"),
        ]
        guard let endpoint = url.url else { throw URLError(.badURL) }
        let data = try await request(endpoint)
        let all = try NASAPlanetContentMapper.cards(from: data, planetID: key)
        let cards = Self.matchingMedia(all, name: name)
        return StarMediaSnapshot(key: key, fetchedAt: .now, cards: cards)
    }

    nonisolated static func matchingMedia(_ cards: [PlanetCardContent], name: String) -> [PlanetCardContent] {
        let pattern =
            "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: name) + "(?![\\p{L}\\p{N}])"
        return Array(
            cards.filter { card in
                let text = (card.title ?? "") + " " + (card.detail ?? "")
                return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
            }.sorted { a, b in
                let aTitle =
                    (a.title ?? "").range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
                let bTitle =
                    (b.title ?? "").range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
                return aTitle && !bTitle
            }.prefix(6))
    }

    func science(identifier: String) async throws -> StarScienceSnapshot {
        // SIMBAD identifiers are exact matches; escape quotes in the ADQL literal.
        let escaped = identifier.replacingOccurrences(of: "'", with: "''")
        let query =
            "SELECT TOP 1 b.main_id,b.otype,b.sp_type,b.plx_value,b.plx_err FROM basic AS b JOIN ident AS i ON b.oid=i.oidref WHERE i.id='\(escaped)'"
        guard var url = URLComponents(string: "https://simbad.cfa.harvard.edu/simbad/sim-tap/sync") else {
            throw URLError(.badURL)
        }
        url.queryItems = [
            URLQueryItem(name: "request", value: "doQuery"),
            URLQueryItem(name: "lang", value: "adql"),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "query", value: query),
        ]
        guard let endpoint = url.url else { throw URLError(.badURL) }
        let data = try await request(endpoint)
        let science = try Self.decodeScience(data)
        let key = Self.key(identifier)
        return StarScienceSnapshot(key: key, fetchedAt: .now, science: science)
    }

    nonisolated static func decodeScience(_ data: Data) throws -> StarScience? {
        struct Response: Decodable { let data: [Row] }
        struct Row: Decodable {
            let value: StarScience
            init(from decoder: Decoder) throws {
                var row = try decoder.unkeyedContainer()
                let identifier = try row.decode(String.self)
                let type = try row.decode(String.self)
                let spectrum = try row.decodeIfPresent(String.self)
                let parallax = try row.decodeIfPresent(Double.self)
                let error = try row.decodeIfPresent(Double.self)
                value = StarScience(
                    identifier: identifier, objectType: type,
                    spectralType: spectrum?.isEmpty == false ? spectrum : nil,
                    parallax: parallax, parallaxError: error)
            }
        }
        return try JSONDecoder().decode(Response.self, from: data).data.first?.value
    }

    private func request(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.timeoutInterval = 20
        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()
        guard let response = response as? HTTPURLResponse, response.statusCode == 200,
            data.count <= 5_000_000
        else { throw URLError(.badServerResponse) }
        return data
    }
}
