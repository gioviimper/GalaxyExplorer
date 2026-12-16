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
        let g =
            280.46061837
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
    static func horizontal(
        raDeg: Double, decDeg: Double,
        latDeg: Double, lstDeg: Double
    ) -> Horizontal {
        let ha = (lstDeg - raDeg) * .pi / 180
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
