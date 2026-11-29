import UIKit

/// 5-tier haptic engine for both Steer iPhone and Co-Pilot iPhones.
@MainActor
final class HapticsManager {
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let softImpact = UIImpactFeedbackGenerator(style: .soft)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let notification = UINotificationFeedbackGenerator()

    init() {
        prepare()
    }

    func prepare() {
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        softImpact.prepare()
        rigidImpact.prepare()
        notification.prepare()
    }

    /// Tier 1: Co-pilot tapped the pedal/power button (light tactile knock).
    func playPaddleTap() {
        lightImpact.impactOccurred(intensity: 0.72)
    }

    /// Tier 2: Co-pilot burst or shook a full wind gust (strong push vibration).
    func playWindGust(strong: Bool = false) {
        if strong {
            heavyImpact.impactOccurred(intensity: 0.95)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(70))
                self.mediumImpact.impactOccurred(intensity: 0.85)
            }
        } else {
            mediumImpact.impactOccurred(intensity: 0.9)
        }
    }

    /// Co-pilot shook during cooldown (tiny playful wiggle).
    func playWindWiggle() {
        softImpact.impactOccurred(intensity: 0.5)
    }

    /// Tier 3: Gate starts glowing — gentle heartbeat prompt on both Steer & Co-Pilot phones.
    func playGateGlow() {
        lightImpact.impactOccurred(intensity: 0.85)
    }

    /// Boat crosses through glowing gate — distinct celebration thump on Steer phone.
    func playGatePassed() {
        heavyImpact.impactOccurred(intensity: 1.0)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(85))
            self.mediumImpact.impactOccurred(intensity: 0.9)
        }
    }

    /// Tier 4: Boat bumped a rock — sharp dual jolt on ALL connected mobile devices!
    func playRockHit() {
        rigidImpact.impactOccurred(intensity: 1.0)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(75))
            self.heavyImpact.impactOccurred(intensity: 0.95)
        }
    }

    /// Tier 5: Reached the shore — joyful triple-tap celebration!
    func playShoreArrived() {
        notification.notificationOccurred(.success)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            self.mediumImpact.impactOccurred(intensity: 0.85)
            try? await Task.sleep(for: .milliseconds(120))
            self.heavyImpact.impactOccurred(intensity: 0.95)
        }
    }
}
