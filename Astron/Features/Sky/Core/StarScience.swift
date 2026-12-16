import Foundation

/// Interprets SIMBAD classifications independently of the media search.
nonisolated struct StarScience: Codable, Sendable {
    let identifier: String
    let objectType: String
    let spectralType: String?
    let parallax: Double?
    let parallaxError: Double?

    var sourceURL: URL? {
        guard var url = URLComponents(string: "https://simbad.cfa.harvard.edu/simbad/sim-id") else {
            return nil
        }
        url.queryItems = [URLQueryItem(name: "Ident", value: identifier)]
        return url.url
    }

    // Conservative interpretation of a published classification, never image captions.
    var stage: (title: String, description: String) {
        switch objectType {
        case "WD*":
            return (
                "White dwarf · Stellar remnant",
                "A remnant of a star that has finished its main nuclear-fusion stages."
            )
        case "Psr", "N*":
            return (
                "Neutron star · Stellar remnant",
                "A compact stellar remnant, rather than a normal fusion-powered star."
            )
        case "BH":
            return (
                "Black hole", "A black hole classification does not describe an active, fusion-powered star."
            )
        default: break
        }
        guard let spectralType,
            !spectralType.contains("+"), !spectralType.contains("/"),
            !spectralType.contains("?"), !spectralType.contains(":"),
            let match = spectralType.range(
                of: "^[OBAFGKM][0-9](?:\\.[0-9]+)?\\s*(Ia[+b]?|Ib|III|II|IV|VI|V|I)(?![IV])",
                options: .regularExpression)
        else {
            return (
                "Not verified",
                "The available catalog classification does not establish an evolutionary stage."
            )
        }
        let classification = String(spectralType[match])
        if classification.hasSuffix("VI") {
            return (
                "Subdwarf",
                "The catalog identifies a subdwarf; no stellar-remnant classification is confirmed here."
            )
        }
        if classification.hasSuffix("IV") {
            return (
                "Subgiant · Evolved star",
                "The luminosity class identifies a star evolving away from the main sequence, not a stellar remnant."
            )
        }
        if classification.hasSuffix("V") {
            return (
                "Main sequence · Active star",
                "The luminosity class identifies a main-sequence star, powered by hydrogen fusion in its core."
            )
        }
        if classification.hasSuffix("III") || classification.hasSuffix("II") {
            return (
                "Giant · Evolved star",
                "The luminosity class identifies an evolved giant, not a confirmed stellar remnant."
            )
        }
        return (
            "Supergiant · Evolved star",
            "The luminosity class identifies an evolved supergiant. This does not mean a supernova has been observed."
        )
    }

    // Reject uncertain parallaxes before converting milliarcseconds to light-years.
    var approximateDistance: Double? {
        guard let parallax, let parallaxError, parallax > 0,
            parallaxError >= 0, parallaxError / parallax <= 0.2
        else { return nil }
        return 1000 / parallax * 3.26156
    }
}
