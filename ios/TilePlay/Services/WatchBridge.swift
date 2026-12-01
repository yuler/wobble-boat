import Foundation
import TilePlayCore
import WatchConnectivity

@MainActor
protocol WatchBridgeDelegate: AnyObject {
    func watchBridgeDidConnectWatch(_ watchPeerID: String)
    func watchBridgeDidDisconnectWatch(_ watchPeerID: String)
    func watchBridgeDidReceiveInput(_ input: ControllerInput, from watchPeerID: String)
}

/// Bridges the paired Apple Watch (via WatchConnectivity) into the local TilePlay LAN session.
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

    func sendStateToWatch(activeGame: GameID?, snapshot: GameSnapshot) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }

        let descriptor = activeGame.map { GameCatalog.descriptor(for: $0) }
        var payload: [String: Any] = [
            "inHub": activeGame == nil,
            "gameTitle": descriptor?.title ?? "拼屏玩",
            "gameIcon": descriptor?.icon ?? "🎮",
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
            guard let type = message["type"] as? String else { return }
            switch type {
            case "watchJoin":
                self.delegate?.watchBridgeDidConnectWatch(self.watchPeerID)
            case "watchLeave":
                self.delegate?.watchBridgeDidDisconnectWatch(self.watchPeerID)
            case "gravity":
                let gx = (message["x"] as? Double) ?? 0
                let gy = (message["y"] as? Double) ?? 0
                self.delegate?.watchBridgeDidReceiveInput(
                    ControllerInput(gravityX: gx, gravityY: gy),
                    from: self.watchPeerID
                )
            case "action":
                if let raw = message["action"] as? String,
                   let action = ControllerAction(rawValue: raw) {
                    self.delegate?.watchBridgeDidReceiveInput(
                        ControllerInput(action: action),
                        from: self.watchPeerID
                    )
                }
            default:
                break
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
