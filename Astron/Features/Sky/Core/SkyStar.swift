import Foundation

// MARK: - Star model and fallback catalog

struct SkyStar: Identifiable {
    let id = UUID()
    let name: String
    let raDeg: Double  // J2000
    let decDeg: Double  // J2000
    let mag: Double
    var hip: Int? = nil
    // Only ephemeris markers link to the shared 3D explorer.
    var body: Planet? = nil

    var displayName: String {
        if !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return name
        }
        if let hip = hip { return "HIP \(hip)" }
        return "Unnamed Star"
    }
}

enum SampleCatalog {
    /// Small fallback list, used only if stars.csv is missing from the app bundle.
    static let stars: [SkyStar] = [
        SkyStar(name: "Sirius", raDeg: 101.287, decDeg: -16.716, mag: -1.46),
        SkyStar(name: "Canopus", raDeg: 95.988, decDeg: -52.696, mag: -0.74),
        SkyStar(name: "Arcturus", raDeg: 213.915, decDeg: 19.182, mag: -0.05),
        SkyStar(name: "Vega", raDeg: 279.235, decDeg: 38.784, mag: 0.03),
        SkyStar(name: "Capella", raDeg: 79.172, decDeg: 45.998, mag: 0.08),
        SkyStar(name: "Rigel", raDeg: 78.634, decDeg: -8.202, mag: 0.13),
        SkyStar(name: "Procyon", raDeg: 114.825, decDeg: 5.225, mag: 0.34),
        SkyStar(name: "Betelgeuse", raDeg: 88.793, decDeg: 7.407, mag: 0.42),
        SkyStar(name: "Altair", raDeg: 297.696, decDeg: 8.868, mag: 0.77),
        SkyStar(name: "Aldebaran", raDeg: 68.980, decDeg: 16.509, mag: 0.85),
        SkyStar(name: "Spica", raDeg: 201.298, decDeg: -11.161, mag: 0.97),
        SkyStar(name: "Antares", raDeg: 247.352, decDeg: -26.432, mag: 1.06),
        SkyStar(name: "Pollux", raDeg: 116.329, decDeg: 28.026, mag: 1.14),
        SkyStar(name: "Fomalhaut", raDeg: 344.413, decDeg: -29.622, mag: 1.16),
        SkyStar(name: "Deneb", raDeg: 310.358, decDeg: 45.280, mag: 1.25),
        SkyStar(name: "Regulus", raDeg: 152.093, decDeg: 11.967, mag: 1.35),
        SkyStar(name: "Polaris", raDeg: 37.955, decDeg: 89.264, mag: 1.98),
    ]
}
