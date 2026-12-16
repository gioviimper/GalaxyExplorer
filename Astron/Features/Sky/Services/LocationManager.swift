import CoreLocation
import Observation

/// Provides the user's latitude/longitude. Needs the Info.plist key
/// NSLocationWhenInUseUsageDescription.
@MainActor
@Observable
final class LocationManager: NSObject, @MainActor CLLocationManagerDelegate {
    var latitude: Double = 45  // fallback until a fix arrives
    var longitude: Double = 0
    var hasFix = false

    private let manager = CLLocationManager()

    // Start only when the map is visible, keeping view initialization free of permission prompts.
    func start() {
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer  // the sky needs little precision
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func stop() { manager.stopUpdatingLocation() }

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
