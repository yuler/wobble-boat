import UIKit

@MainActor
final class HapticsManager {
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let softImpact = UIImpactFeedbackGenerator(style: .soft)
    private let notification = UINotificationFeedbackGenerator()

    init() {
        prepare()
    }

    func prepare() {
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        softImpact.prepare()
        notification.prepare()
    }

    /// Gate starts glowing: light tap on steer device so child can keep eyes on iPad.
    func playGateGlow() {
        lightImpact.impactOccurred(intensity: 0.8)
    }

    /// Boat crosses through glowing gate: distinct strong vibration on steer device.
    func playGatePassed() {
        heavyImpact.impactOccurred(intensity: 1.0)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(90))
            self.mediumImpact.impactOccurred(intensity: 0.9)
        }
    }

    /// Wind phone fires a full gust.
    func playWindGust() {
        mediumImpact.impactOccurred(intensity: 0.95)
    }

    /// Wind phone shook while still refilling (small wiggle).
    func playWindWiggle() {
        softImpact.impactOccurred(intensity: 0.55)
    }

    /// Boat reaches the shore.
    func playShoreArrived() {
        notification.notificationOccurred(.success)
    }
}
