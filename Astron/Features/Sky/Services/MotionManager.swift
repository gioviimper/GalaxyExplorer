import CoreMotion
import Observation

/// Reports the direction the back of the phone is pointing, as azimuth/altitude in radians.
/// Works on a real device only (the Simulator has no motion sensors).
@MainActor
@Observable
final class MotionManager {
    /// x = azimuth (0 = north, increasing east), y = altitude above horizon.
    var pointing = SIMD2<Double>(0, 0)

    private let mm = CMMotionManager()

    func start() {
        guard mm.isDeviceMotionAvailable, !mm.isDeviceMotionActive else { return }
        mm.deviceMotionUpdateInterval = 1.0 / 30.0
        mm.startDeviceMotionUpdates(using: .xTrueNorthZVertical, to: .main) { [weak self] motion, _ in
            guard let self, let r = motion?.attitude.rotationMatrix else { return }
            // Back-camera direction in the reference frame (X = north, Y = west, Z = up).
            let n = -r.m31, w = -r.m32, u = -r.m33
            var az = atan2(-w, n)  // east = -west
            if az < 0 { az += 2 * .pi }
            // Core Motion delivers this callback on the main queue specified above.
            let direction = SIMD2(az, asin(max(-1, min(1, u))))
            MainActor.assumeIsolated {
                self.pointing = direction
            }
        }
    }

    func stop() { mm.stopDeviceMotionUpdates() }

    isolated deinit { mm.stopDeviceMotionUpdates() }
}
