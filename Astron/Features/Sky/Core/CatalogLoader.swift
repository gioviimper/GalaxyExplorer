import Foundation

/// Loads stars.csv from the app bundle. Expected header: hip,name,ra,dec,mag
/// (ra and dec in degrees). Falls back to the small sample list if the file is missing.
enum CatalogLoader {
    static func loadStars() -> [SkyStar] {
        guard let url = Bundle.main.url(forResource: "stars", withExtension: "csv"),
            let text = try? String(contentsOf: url, encoding: .utf8)
        else { return SampleCatalog.stars }

        var result: [SkyStar] = []
        result.reserveCapacity(10_000)

        for line in text.split(whereSeparator: \.isNewline).dropFirst() {
            let c = line.split(separator: ",", omittingEmptySubsequences: false)
            guard c.count == 5,
                let ra = Double(c[2]),
                let dec = Double(c[3]),
                let mag = Double(c[4])
            else { continue }
            result.append(
                SkyStar(
                    name: String(c[1]), raDeg: ra, decDeg: dec,
                    mag: mag, hip: Int(c[0])))
        }
        return result.isEmpty ? SampleCatalog.stars : result
    }
}
