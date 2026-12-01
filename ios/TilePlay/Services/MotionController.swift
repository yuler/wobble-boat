import CoreMotion
import Foundation
import TilePlayCore

/// Unified CoreMotion gravity & shake controller shared across all TilePlay games.
/// Supports 1D/2D gravity tilt with zero-point recalibration and 3-axis shake impulses.
@MainActor
final class MotionController {
    private let manager = CMMotionManager()
    private var activeCapabilities: Set<MotionCapability> = []
    private var smoothedX: Double = 0
    private var smoothedY: Double = 0
    private var zeroRollOffset: Double = 0
    private var zeroPitchOffset: Double = 0
    private var lastRawRoll: Double = 0
    private var lastRawPitch: Double = 0
    private var lastShakeTimestamp: TimeInterval = 0

    var onGravityChange: ((Double, Double) -> Void)?
    var onShakeImpulse: (() -> Void)?

    func configure(capabilities: [MotionCapability]) {
        let next = Set(capabilities)
        guard !next.isEmpty else {
            stop()
            return
        }
        activeCapabilities = next
        startUpdates()
    }

    /// Sets the current holding posture as neutral (0, 0) for comfortable gravity steering.
    func recalibrateZero() {
        zeroRollOffset = lastRawRoll
        zeroPitchOffset = lastRawPitch
        smoothedX = 0
        smoothedY = 0
        onGravityChange?(0, 0)
    }

    func stop() {
        if manager.isDeviceMotionActive {
            manager.stopDeviceMotionUpdates()
        }
        activeCapabilities.removeAll()
        smoothedX = 0
        smoothedY = 0
    }

    private func startUpdates() {
        guard manager.isDeviceMotionAvailable else { return }
        let wantsGravity = activeCapabilities.contains(.gravity1D) || activeCapabilities.contains(.gravity2D)
        let wantsShake = activeCapabilities.contains(.shakeImpulse)
        guard wantsGravity || wantsShake else {
            stop()
            return
        }

        if manager.isDeviceMotionActive {
            manager.stopDeviceMotionUpdates()
        }

        manager.deviceMotionUpdateInterval = wantsShake ? (1.0 / 60.0) : (1.0 / 50.0)
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }

            if wantsGravity {
                self.lastRawRoll = motion.attitude.roll
                self.lastRawPitch = motion.attitude.pitch

                let maxTiltRadians = 0.65
                let rawX = max(-1.0, min(1.0, (motion.attitude.roll - self.zeroRollOffset) / maxTiltRadians))
                let deadX = abs(rawX) < 0.06 ? 0.0 : rawX
                self.smoothedX = self.smoothedX * 0.72 + deadX * 0.28

                var nextY = 0.0
                if self.activeCapabilities.contains(.gravity2D) {
                    let rawY = max(-1.0, min(1.0, (motion.attitude.pitch - self.zeroPitchOffset) / maxTiltRadians))
                    let deadY = abs(rawY) < 0.06 ? 0.0 : rawY
                    self.smoothedY = self.smoothedY * 0.72 + deadY * 0.28
                    nextY = self.smoothedY
                }
                self.onGravityChange?(self.smoothedX, nextY)
            }

            if wantsShake {
                let a = motion.userAcceleration
                let magnitude = sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
                let now = Date().timeIntervalSinceReferenceDate
                if magnitude > 1.35 && (now - self.lastShakeTimestamp) > 0.22 {
                    self.lastShakeTimestamp = now
                    self.onShakeImpulse?()
                }
            }
        }
    }
}
