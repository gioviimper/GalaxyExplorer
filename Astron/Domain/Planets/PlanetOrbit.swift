import Foundation
import simd

/// JPL mean elements and century rates for 1800–2050.
/// https://ssd.jpl.nasa.gov/planets/approx_pos.html
struct PlanetOrbit {
    private static let elements: [[Double]] = [
        [0.38709927, 0.20563593, 7.00497902, 252.25032350, 77.45779628, 48.33076593],
        [0.00000037, 0.00001906, -0.00594749, 149472.67411175, 0.16047689, -0.12534081],
        [0.72333566, 0.00677672, 3.39467605, 181.97909950, 131.60246718, 76.67984255],
        [0.00000390, -0.00004107, -0.00078890, 58517.81538729, 0.00268329, -0.27769418],
        [1.00000261, 0.01671123, -0.00001531, 100.46457166, 102.93768193, 0.0],
        [0.00000562, -0.00004392, -0.01294668, 35999.37244981, 0.32327364, 0.0],
        [1.52371034, 0.09339410, 1.84969142, -4.55343205, -23.94362959, 49.55953891],
        [0.00001847, 0.00007882, -0.00813131, 19140.30268499, 0.44441088, -0.29257343],
        [5.20288700, 0.04838624, 1.30439695, 34.39644051, 14.72847983, 100.47390909],
        [-0.00011607, -0.00013253, -0.00183714, 3034.74612775, 0.21252668, 0.20469106],
        [9.53667594, 0.05386179, 2.48599187, 49.95424423, 92.59887831, 113.66242448],
        [-0.00125060, -0.00050991, 0.00193609, 1222.49362201, -0.41897216, -0.28867794],
        [19.18916464, 0.04725744, 0.77263783, 313.23810451, 170.95427630, 74.01692503],
        [-0.00196176, -0.00004397, -0.00242939, 428.48202785, 0.40805281, 0.04240589],
        [30.06992276, 0.00859048, 1.77004347, -55.12002969, 44.96476227, 131.78422574],
        [0.00026291, 0.00005105, 0.00035372, 218.45945325, -0.32241464, -0.00508664],
    ]


    let semiMajorAxis: Double
    let eccentricity: Double
    let initialMean: Double
    let dailyMotion: Double
    let periapsis: SIMD3<Double>
    let transverse: SIMD3<Double>

    // Rows alternate between J2000 values and their rates per Julian century.
    static func planets(daysSinceJ2000 days: Double) -> [PlanetOrbit] {
        stride(from: 0, to: elements.count, by: 2).map { row in
            let rate = elements[row + 1]
            let values = zip(elements[row], rate).map { $0 + $1 * (days / 36525) }
            let rad = Double.pi / 180
            let i = values[2] * rad
            let node = values[5] * rad
            let w = (values[4] - values[5]) * rad
            let ascending = SIMD3(cos(node), sin(node), 0)
            let perpendicular = SIMD3(-sin(node) * cos(i), cos(node) * cos(i), sin(i))
            return PlanetOrbit(
                semiMajorAxis: values[0], eccentricity: values[1],
                initialMean: (values[3] - values[4]) * rad,
                dailyMotion: (rate[3] - rate[4]) * rad / 36525,
                periapsis: ascending * cos(w) + perpendicular * sin(w),
                transverse: perpendicular * cos(w) - ascending * sin(w))
        }
    }

    /// Solve Kepler's equation so the body travels faster near perihelion.
    func position(afterDays days: Double = 0) -> SIMD3<Double> {
        let mean = initialMean + days * dailyMotion
        var anomaly = mean
        let e = eccentricity
        for _ in 0..<6 { anomaly -= (anomaly - e * sin(anomaly) - mean) / (1 - e * cos(anomaly)) }
        let x = semiMajorAxis * (cos(anomaly) - e)
        let y = semiMajorAxis * sqrt(1 - e * e) * sin(anomaly)
        return periapsis * x + transverse * y
    }
}
