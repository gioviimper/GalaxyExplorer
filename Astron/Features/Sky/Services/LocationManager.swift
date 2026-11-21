import Combine
import CoreLocation

/// Provides the user's latitude/longitude. Needs the Info.plist key
/// NSLocationWhenInUseUsageDescription.
final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var latitude: Double = 45     // fallback until a fix arrives
    @Published var longitude: Double = 0
    @Published var hasFix = false

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer  // the sky needs little precision
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    deinit { manager.stopUpdatingLocation() }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last else { return }
        latitude = l.coordinate.latitude
        longitude = l.coordinate.longitude
        hasFix = true
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Keep the fallback coordinates; the sky will still render.
    }
}
