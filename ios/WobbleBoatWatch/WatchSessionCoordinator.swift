import CoreMotion
import Foundation
import Observation
import WatchConnectivity
import WatchKit

@MainActor
@Observable
final class WatchSessionCoordinator: NSObject {
    private(set) var isPhoneReachable: Bool = false
    private(set) var boatHeading: Double = 0
    private(set) var isWaitingAtGate: Bool = false
    private(set) var isArrived: Bool = false
    private(set) var levelTitle: String = "🦆 鸭鸭小浅溪"
    private(set) var gatesPassed: Int = 0
    private(set) var rockFlash: Bool = false
    var crownTilt: Double = 0

    private let motion = CMMotionManager()
    private var smoothedMotionTilt: Double = 0
    private var lastSentTilt: Double = 0
    private var lastEventSeq: Int = 0
    private var isActive = false

    override init() {
        super.init()
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }
    }

    func activate() {
        guard !isActive else { return }
        isActive = true
        sendWatchJoin()
        startMotionUpdates()
    }

    func deactivate() {
        guard isActive else { return }
        isActive = false
        stopMotionUpdates()
        sendMessage(["type": "watchLeave"])
    }

    func applyCrownTilt(_ value: Double) {
        let clamped = max(-1.0, min(1.0, value))
        crownTilt = clamped
        sendSteerIfChanged(clamped)
    }

    func requestReplay() {
        WKInterfaceDevice.current().play(.click)
        sendMessage(["type": "replay"])
    }

    // MARK: - CoreMotion Wrist Tilt

    private func startMotionUpdates() {
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 35.0
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            let raw = max(-1.0, min(1.0, data.attitude.roll / 0.65))
            let deadzoned = abs(raw) < 0.07 ? 0.0 : raw
            self.smoothedMotionTilt = self.smoothedMotionTilt * 0.72 + deadzoned * 0.28
            // Combine wrist tilt with optional Digital Crown offset
            let combined = max(-1.0, min(1.0, self.smoothedMotionTilt + self.crownTilt * 0.6))
            self.sendSteerIfChanged(combined)
        }
    }

    private func stopMotionUpdates() {
        if motion.isDeviceMotionActive {
            motion.stopDeviceMotionUpdates()
        }
    }

    private func sendWatchJoin() {
        sendMessage(["type": "watchJoin"])
    }

    private func sendSteerIfChanged(_ value: Double) {
        guard isPhoneReachable else { return }
        if abs(value - lastSentTilt) >= 0.03 {
            lastSentTilt = value
            sendMessage(["type": "steer", "value": value])
        }
    }

    private func sendMessage(_ payload: [String: Any]) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }
        session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
    }

    private func handleEvent(kind: String) {
        switch kind {
        case "gateGlowStarted":
            WKInterfaceDevice.current().play(.click)
        case "gatePassed":
            WKInterfaceDevice.current().play(.success)
        case "rockHit":
            WKInterfaceDevice.current().play(.failure)
            rockFlash = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                self.rockFlash = false
            }
        case "shoreArrived":
            WKInterfaceDevice.current().play(.notification)
        default:
            break
        }
    }
}

extension WatchSessionCoordinator: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let reachable = (activationState == .activated) && session.isReachable
        Task { @MainActor [weak self] in
            self?.isPhoneReachable = reachable
            if reachable { self?.sendWatchJoin() }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor [weak self] in
            self?.isPhoneReachable = reachable
            if reachable { self?.sendWatchJoin() }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let heading = message["heading"] as? Double { self.boatHeading = heading }
            if let waiting = message["waiting"] as? Bool { self.isWaitingAtGate = waiting }
            if let arrived = message["arrived"] as? Bool { self.isArrived = arrived }
            if let passed = message["gatesPassed"] as? Int { self.gatesPassed = passed }
            if let icon = message["levelIcon"] as? String, let name = message["levelName"] as? String {
                self.levelTitle = "\(icon) \(name)"
            }
            if let seq = message["eventSeq"] as? Int, seq > self.lastEventSeq, let kind = message["eventKind"] as? String {
                self.lastEventSeq = seq
                self.handleEvent(kind: kind)
            }
        }
    }
}
