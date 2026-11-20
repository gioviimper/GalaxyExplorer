import Foundation

/// Pure astronomy math. No UI, only Foundation, so it is easy to unit-test.
/// Angles are in degrees unless a name or comment says radians.
enum AstroCore {

    // MARK: - Time

    /// Julian Date for a Foundation `Date` (UTC).
    static func julianDate(_ date: Date) -> Double {
        date.timeIntervalSince1970 / 86_400.0 + 2_440_587.5
    }

    static func normalize360(_ deg: Double) -> Double {
        var d = deg.truncatingRemainder(dividingBy: 360)
        if d < 0 { d += 360 }
        return d
    }

    /// Greenwich Mean Sidereal Time in degrees.
    static func gmst(jd: Double) -> Double {
        let d = jd - 2_451_545.0
        let t = d / 36_525.0
        let g = 280.46061837
            + 360.98564736629 * d
            + 0.000387933 * t * t
            - t * t * t / 38_710_000.0
        return normalize360(g)
    }

    /// Local Sidereal Time in degrees. Longitude is positive east.
    static func lst(date: Date, longitudeDeg: Double) -> Double {
        normalize360(gmst(jd: julianDate(date)) + longitudeDeg)
    }

    // MARK: - Coordinates

    struct Horizontal {
        /// Altitude above the horizon, radians.
        var alt: Double
        /// Azimuth from north, increasing eastward, radians (0...2π).
        var az: Double

        /// Unit vector in the local East-North-Up frame.
        var enu: SIMD3<Double> {
            SIMD3(cos(alt) * sin(az), cos(alt) * cos(az), sin(alt))
        }
    }

    /// Converts J2000 equatorial coordinates (RA/Dec) to local horizontal coordinates.
    /// Precession, nutation, aberration and refraction are ignored for now.
    static func horizontal(raDeg: Double, decDeg: Double,
                           latDeg: Double, lstDeg: Double) -> Horizontal {
        let ha  = (lstDeg - raDeg) * .pi / 180
        let dec = decDeg * .pi / 180
        let lat = latDeg * .pi / 180

        let sinAlt = sin(dec) * sin(lat) + cos(dec) * cos(lat) * cos(ha)
        let alt = asin(max(-1, min(1, sinAlt)))

        let y = -sin(ha) * cos(dec)
        let x = sin(dec) * cos(lat) - cos(dec) * sin(lat) * cos(ha)
        var az = atan2(y, x)
        if az < 0 { az += 2 * .pi }

        return Horizontal(alt: alt, az: az)
    }
}

// MARK: - Star model and fallback catalog

struct SkyStar: Identifiable {
    let id = UUID()
    let name: String
    let raDeg: Double   // J2000
    let decDeg: Double  // J2000
    let mag: Double
    var hip: Int? = nil
}

enum SampleCatalog {
    /// Small fallback list, used only if stars.csv is missing from the app bundle.
    static let stars: [SkyStar] = [
        SkyStar(name: "Sirius",     raDeg: 101.287, decDeg: -16.716, mag: -1.46),
        SkyStar(name: "Canopus",    raDeg:  95.988, decDeg: -52.696, mag: -0.74),
        SkyStar(name: "Arcturus",   raDeg: 213.915, decDeg:  19.182, mag: -0.05),
        SkyStar(name: "Vega",       raDeg: 279.235, decDeg:  38.784, mag:  0.03),
        SkyStar(name: "Capella",    raDeg:  79.172, decDeg:  45.998, mag:  0.08),
        SkyStar(name: "Rigel",      raDeg:  78.634, decDeg:  -8.202, mag:  0.13),
        SkyStar(name: "Procyon",    raDeg: 114.825, decDeg:   5.225, mag:  0.34),
        SkyStar(name: "Betelgeuse", raDeg:  88.793, decDeg:   7.407, mag:  0.42),
        SkyStar(name: "Altair",     raDeg: 297.696, decDeg:   8.868, mag:  0.77),
        SkyStar(name: "Aldebaran",  raDeg:  68.980, decDeg:  16.509, mag:  0.85),
        SkyStar(name: "Spica",      raDeg: 201.298, decDeg: -11.161, mag:  0.97),
        SkyStar(name: "Antares",    raDeg: 247.352, decDeg: -26.432, mag:  1.06),
        SkyStar(name: "Pollux",     raDeg: 116.329, decDeg:  28.026, mag:  1.14),
        SkyStar(name: "Fomalhaut",  raDeg: 344.413, decDeg: -29.622, mag:  1.16),
        SkyStar(name: "Deneb",      raDeg: 310.358, decDeg:  45.280, mag:  1.25),
        SkyStar(name: "Regulus",    raDeg: 152.093, decDeg:  11.967, mag:  1.35),
        SkyStar(name: "Polaris",    raDeg:  37.955, decDeg:  89.264, mag:  1.98),
    ]
}
