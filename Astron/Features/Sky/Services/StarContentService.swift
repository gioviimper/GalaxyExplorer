import CryptoKit
import Foundation

nonisolated struct StarScience: Codable, Sendable {
    let identifier: String
    let objectType: String
    let spectralType: String?
    let parallax: Double?
    let parallaxError: Double?

    var sourceURL: URL {
        var url = URLComponents(string: "https://simbad.cfa.harvard.edu/simbad/sim-id")!
        url.queryItems = [URLQueryItem(name: "Ident", value: identifier)]
        return url.url!
    }

    // Conservative interpretation of a published classification, never image captions.
    var stage: (title: String, description: String) {
        switch objectType {
        case "WD*": return ("White dwarf · Stellar remnant", "A remnant of a star that has finished its main nuclear-fusion stages.")
        case "Psr", "N*": return ("Neutron star · Stellar remnant", "A compact stellar remnant, rather than a normal fusion-powered star.")
        case "BH": return ("Black hole", "A black hole classification does not describe an active, fusion-powered star.")
        default: break
        }
        guard let spectralType,
              !spectralType.contains("+"), !spectralType.contains("/"),
              !spectralType.contains("?"), !spectralType.contains(":"),
              let match = spectralType.range(
                of: "^[OBAFGKM][0-9](?:\\.[0-9]+)?\\s*(Ia[+b]?|Ib|III|II|IV|VI|V|I)(?![IV])",
                options: .regularExpression)
        else { return ("Not verified", "The available catalog classification does not establish an evolutionary stage.") }
        let classification = String(spectralType[match])
        if classification.hasSuffix("VI") {
            return ("Subdwarf", "The catalog identifies a subdwarf; no stellar-remnant classification is confirmed here.")
        }
        if classification.hasSuffix("IV") {
            return ("Subgiant · Evolved star", "The luminosity class identifies a star evolving away from the main sequence, not a stellar remnant.")
        }
        if classification.hasSuffix("V") {
            return ("Main sequence · Active star", "The luminosity class identifies a main-sequence star, powered by hydrogen fusion in its core.")
        }
        if classification.hasSuffix("III") || classification.hasSuffix("II") {
            return ("Giant · Evolved star", "The luminosity class identifies an evolved giant, not a confirmed stellar remnant.")
        }
        return ("Supergiant · Evolved star", "The luminosity class identifies an evolved supergiant. This does not mean a supernova has been observed.")
    }

    var approximateDistance: Double? {
        guard let parallax, let parallaxError, parallax > 0,
              parallaxError >= 0, parallaxError / parallax <= 0.2 else { return nil }
        return 1000 / parallax * 3.26156
    }
}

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
        var url = URLComponents(string: "https://images-api.nasa.gov/search")!
        url.queryItems = [URLQueryItem(name: "q", value: name + " star"),
                          URLQueryItem(name: "media_type", value: "image"),
                          URLQueryItem(name: "page_size", value: "60")]
        let data = try await request(url.url!)
        let all = try NASAPlanetContentMapper.cards(from: data, planetID: key)
        let cards = Self.matchingMedia(all, name: name)
        let snapshot = StarMediaSnapshot(key: key, fetchedAt: .now, cards: cards)
        return snapshot
    }

    nonisolated static func matchingMedia(_ cards: [PlanetCardContent], name: String) -> [PlanetCardContent] {
        let pattern = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: name) + "(?![\\p{L}\\p{N}])"
        return Array(cards.filter { card in
            let text = (card.title ?? "") + " " + (card.detail ?? "")
            return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }.sorted { a, b in
            let aTitle = (a.title ?? "").range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
            let bTitle = (b.title ?? "").range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
            return aTitle && !bTitle
        }.prefix(6))
    }

    func science(identifier: String) async throws -> StarScienceSnapshot {
        // SIMBAD identifiers are exact matches; escape quotes in the ADQL literal.
        let escaped = identifier.replacingOccurrences(of: "'", with: "''")
        let query = "SELECT TOP 1 b.main_id,b.otype,b.sp_type,b.plx_value,b.plx_err FROM basic AS b JOIN ident AS i ON b.oid=i.oidref WHERE i.id='\(escaped)'"
        var url = URLComponents(string: "https://simbad.cfa.harvard.edu/simbad/sim-tap/sync")!
        url.queryItems = [URLQueryItem(name: "request", value: "doQuery"),
                          URLQueryItem(name: "lang", value: "adql"),
                          URLQueryItem(name: "format", value: "json"),
                          URLQueryItem(name: "query", value: query)]
        let data = try await request(url.url!)
        let science = try Self.decodeScience(data)
        let key = Self.key(identifier)
        let snapshot = StarScienceSnapshot(key: key, fetchedAt: .now, science: science)
        return snapshot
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
                value = StarScience(identifier: identifier, objectType: type,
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
              data.count <= 5_000_000 else { throw URLError(.badServerResponse) }
        return data
    }

}
