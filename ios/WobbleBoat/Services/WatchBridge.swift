import Foundation
import WatchConnectivity
import WobbleBoatCore

@MainActor
protocol WatchBridgeDelegate: AnyObject {
    func watchBridgeDidConnectWatch(_ watchPeerID: String)
    func watchBridgeDidDisconnectWatch(_ watchPeerID: String)
    func watchBridgeDidReceiveSteer(_ value: Double, from watchPeerID: String)
    func watchBridgeDidRequestReplay(from watchPeerID: String)
}

/// Bridges the paired Apple Watch (via WatchConnectivity) into the local LAN game session.
final class WatchBridge: NSObject {
    weak var delegate: WatchBridgeDelegate?
    let watchPeerID: String
    private var lastReachable = false

    init(phonePeerID: String) {
        self.watchPeerID = "Watch-via-\(phonePeerID)"
        super.init()
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }
    }

    func sendStateToWatch(snapshot: GameSnapshot) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }

        var payload: [String: Any] = [
            "heading": snapshot.boatHeading,
            "waiting": snapshot.isWaitingAtGate,
            "arrived": snapshot.phase == .arrived,
            "levelName": snapshot.currentLevel.name,
            "levelIcon": snapshot.currentLevel.icon,
            "gatesPassed": snapshot.gatesPassed
        ]
        if let event = snapshot.latestEvent {
            payload["eventSeq"] = event.sequence
            payload["eventKind"] = event.kind.rawValue
        }
        session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
    }
}

extension WatchBridge: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let reachable = (activationState == .activated) && session.isReachable
        updateReachability(reachable)
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        updateReachability(session.isReachable)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let type = message["type"] as? String {
                switch type {
                case "watchJoin":
                    self.delegate?.watchBridgeDidConnectWatch(self.watchPeerID)
                case "watchLeave":
                    self.delegate?.watchBridgeDidDisconnectWatch(self.watchPeerID)
                case "steer":
                    if let value = message["value"] as? Double {
                        self.delegate?.watchBridgeDidReceiveSteer(value, from: self.watchPeerID)
                    }
                case "replay":
                    self.delegate?.watchBridgeDidRequestReplay(from: self.watchPeerID)
                default:
                    break
                }
            }
        }
    }

    private func updateReachability(_ reachable: Bool) {
        guard reachable != lastReachable else { return }
        lastReachable = reachable
        Task { @MainActor [weak self] in
            guard let self else { return }
            if !reachable {
                self.delegate?.watchBridgeDidDisconnectWatch(self.watchPeerID)
            }
        }
    }
}
