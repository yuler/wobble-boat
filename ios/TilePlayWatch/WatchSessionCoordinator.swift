import CoreMotion
import Foundation
import Observation
import WatchConnectivity
import WatchKit

/// Universal Apple Watch gravity & crown controller for TilePlay (拼屏玩).
@MainActor
@Observable
final class WatchSessionCoordinator: NSObject {
    private(set) var isPhoneReachable: Bool = false
    private(set) var isInHub: Bool = true
    private(set) var gameTitle: String = "拼屏玩"
    private(set) var gameIcon: String = "🧩"
    private(set) var boatHeading: Double = 0
    private(set) var isWaitingAtGate: Bool = false
    private(set) var isArrived: Bool = false
    private(set) var levelTitle: String = "🦆 鸭鸭小浅溪"
    private(set) var gatesPassed: Int = 0
    private(set) var rockFlash: Bool = false
    var crownTilt: Double = 0

    private let motion = CMMotionManager()
    private var smoothedMotionTilt: Double = 0
    private var zeroRollOffset: Double = 0
    private var lastRawRoll: Double = 0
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

    func recalibrateZero() {
        zeroRollOffset = lastRawRoll
        smoothedMotionTilt = 0
        crownTilt = 0
        WKInterfaceDevice.current().play(.click)
        sendGravityIfChanged(0, force: true)
    }

    func applyCrownTilt(_ value: Double) {
        let clamped = max(-1.0, min(1.0, value))
        crownTilt = clamped
        sendGravityIfChanged(clamped)
    }

    func requestReplay() {
        WKInterfaceDevice.current().play(.click)
        sendMessage(["type": "action", "action": "replay"])
    }

    // MARK: - CoreMotion Wrist Gravity Sensing

    private func startMotionUpdates() {
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 35.0
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            self.lastRawRoll = data.attitude.roll
            let raw = max(-1.0, min(1.0, (data.attitude.roll - self.zeroRollOffset) / 0.65))
            let deadzoned = abs(raw) < 0.07 ? 0.0 : raw
            self.smoothedMotionTilt = self.smoothedMotionTilt * 0.72 + deadzoned * 0.28
            let combined = max(-1.0, min(1.0, self.smoothedMotionTilt + self.crownTilt * 0.6))
            self.sendGravityIfChanged(combined)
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

    private func sendGravityIfChanged(_ value: Double, force: Bool = false) {
        guard isPhoneReachable else { return }
        if force || abs(value - lastSentTilt) >= 0.03 {
            lastSentTilt = value
            sendMessage(["type": "gravity", "x": value, "y": 0.0])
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
            if reachable {
                self?.sendWatchJoin()
            }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor [weak self] in
            self?.isPhoneReachable = reachable
            if reachable {
                self?.sendWatchJoin()
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let inHub = message["inHub"] as? Bool
        let gameTitle = message["gameTitle"] as? String
        let gameIcon = message["gameIcon"] as? String
        let heading = message["heading"] as? Double
        let waiting = message["waiting"] as? Bool
        let arrived = message["arrived"] as? Bool
        let levelName = message["levelName"] as? String
        let levelIcon = message["levelIcon"] as? String
        let gatesPassed = message["gatesPassed"] as? Int
        let eventSeq = message["eventSeq"] as? Int
        let eventKind = message["eventKind"] as? String

        Task { @MainActor [weak self] in
            guard let self else { return }
            if let inHub { self.isInHub = inHub }
            if let gameTitle { self.gameTitle = gameTitle }
            if let gameIcon { self.gameIcon = gameIcon }
            if let heading { self.boatHeading = heading }
            if let waiting { self.isWaitingAtGate = waiting }
            if let arrived { self.isArrived = arrived }
            if let levelIcon, let levelName {
                self.levelTitle = "\(levelIcon) \(levelName)"
            }
            if let gatesPassed { self.gatesPassed = gatesPassed }
            if let eventSeq, let eventKind, eventSeq > self.lastEventSeq {
                self.lastEventSeq = eventSeq
                self.handleEvent(kind: eventKind)
            }
        }
    }
}
