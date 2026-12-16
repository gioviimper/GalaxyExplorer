import Foundation
import simd

/// JPL orbital elements and century rates for 1800–2050.
/// https://ssd.jpl.nasa.gov/planets/approx_pos.html
enum SkyEphemeris {
    static func objects(date: Date, latitude: Double, lst: Double) -> [SkyStar] {
        let days = AstroCore.julianDate(date) - 2_451_545
        let rad = Double.pi / 180
        let tilt = simd_quatd(angle: 23.43928 * rad, axis: [1, 0, 0])
        func object(_ body: Planet, _ p: SIMD3<Double>) -> SkyStar {
            SkyStar(
                name: body.name, raDeg: AstroCore.normalize360(atan2(p.y, p.x) / rad),
                decDeg: asin(simd_normalize(p).z) / rad, mag: 0, body: body)
        }

        let positions = PlanetOrbit.planets(daysSinceJ2000: days).map { $0.position() }
        let earth = positions[2]
        var result = [object(.sun, tilt.act(-earth))]
        for index in positions.indices where index != 2 {
            result.append(object(Planet.all[index + 1], tilt.act(positions[index] - earth)))
        }

        // Leading lunar periodic terms and observer parallax in Earth radii.
        let m = (134.963 + 13.064993 * days) * rad
        let f = (93.272 + 13.229350 * days) * rad
        let d = (297.850 + 12.190749 * days) * rad
        let s = (357.529 + 0.9856003 * days) * rad
        let correction =
            6.289 * sin(m) + 1.274 * sin(2 * d - m) + 0.658 * sin(2 * d) + 0.214 * sin(2 * m) - 0.186 * sin(s)
        // Convert mean longitude of date to the J2000 ecliptic of the star catalog.
        let precession = 1.397 * days / 36525
        let lon = (218.316 + 13.176396 * days + correction - precession) * rad
        let lat = (5.128 * sin(f) + 0.280 * sin(m + f) + 0.277 * sin(m - f) + 0.173 * sin(2 * d - f)) * rad
        let distance = 60.27 - 3.28 * cos(m) - 0.58 * cos(2 * d - m)
        let moon = SIMD3(cos(lon) * cos(lat), sin(lon) * cos(lat), sin(lat)) * distance
        let observer = SIMD3(
            cos(latitude * rad) * cos(lst * rad), cos(latitude * rad) * sin(lst * rad), sin(latitude * rad))
        result.append(object(.moon, tilt.act(moon) - observer))
        return result
    }
}
