import CoreMotion
import Foundation

/// Reads CoreMotion roll (for portrait Steer iPhone) and 3-axis acceleration peaks (for Wind iPhone).
@MainActor
final class MotionController {
    private let manager = CMMotionManager()
    private var smoothedTilt: Double = 0
    private var lastShakeTimestamp: TimeInterval = 0

    var onSteerTilt: ((Double) -> Void)?
    var onWindShake: (() -> Void)?

    func startSteer() {
        stop()
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 50.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            // Portrait roll: flat = 0, tilt left = negative (up river), tilt right = positive (down river)
            let maxTiltRadians = 0.65
            let raw = max(-1.0, min(1.0, motion.attitude.roll / maxTiltRadians))
            // Small deadzone so holding phone roughly flat goes straight
            let deadzoned = abs(raw) < 0.06 ? 0.0 : raw
            self.smoothedTilt = self.smoothedTilt * 0.72 + deadzoned * 0.28
            self.onSteerTilt?(self.smoothedTilt)
        }
    }

    func startWind() {
        stop()
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            let a = motion.userAcceleration
            let magnitude = sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
            let now = Date().timeIntervalSinceReferenceDate
            // Orientation-agnostic shake peak threshold (~1.35g), with short local debounce
            if magnitude > 1.35 && (now - self.lastShakeTimestamp) > 0.22 {
                self.lastShakeTimestamp = now
                self.onWindShake?()
            }
        }
    }

    func stop() {
        if manager.isDeviceMotionActive {
            manager.stopDeviceMotionUpdates()
        }
        smoothedTilt = 0
    }
}
