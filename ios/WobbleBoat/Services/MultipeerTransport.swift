import Foundation
import MultipeerConnectivity
import WobbleBoatCore

@MainActor
protocol MultipeerTransportDelegate: AnyObject {
    func transport(_ transport: MultipeerTransport, didConnectPeer peerID: String)
    func transport(_ transport: MultipeerTransport, didDisconnectPeer peerID: String)
    func transport(_ transport: MultipeerTransport, didReceive message: WireMessage, from peerID: String)
}

/// Zero-prompt local peer-to-peer transport using Multipeer Connectivity.
final class MultipeerTransport: NSObject {
    static let serviceType = "wobble-boat"

    let localPeerIDString: String
    private let mcPeerID: MCPeerID
    private let session: MCSession
    private let advertiser: MCNearbyServiceAdvertiser
    private let browser: MCNearbyServiceBrowser

    weak var delegate: MultipeerTransportDelegate?

    private var peerMap: [String: MCPeerID] = [:]
    private var isStarted = false

    init(localPeerIDString: String) {
        self.localPeerIDString = localPeerIDString
        self.mcPeerID = MCPeerID(displayName: localPeerIDString)
        self.session = MCSession(peer: mcPeerID, securityIdentity: nil, encryptionPreference: .none)
        self.advertiser = MCNearbyServiceAdvertiser(peer: mcPeerID, discoveryInfo: nil, serviceType: Self.serviceType)
        self.browser = MCNearbyServiceBrowser(peer: mcPeerID, serviceType: Self.serviceType)
        super.init()

        session.delegate = self
        advertiser.delegate = self
        browser.delegate = self
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        advertiser.startAdvertisingPeer()
        browser.startBrowsingForPeers()
    }

    func stop() {
        guard isStarted else { return }
        isStarted = false
        advertiser.stopAdvertisingPeer()
        browser.stopBrowsingForPeers()
        session.disconnect()
    }

    var connectedPeerIDs: [String] {
        session.connectedPeers.map(\.displayName)
    }

    func send(_ message: WireMessage, to peerIDs: [String]? = nil, reliable: Bool = true) {
        let targets: [MCPeerID]
        if let peerIDs {
            targets = peerIDs.compactMap { peerMap[$0] }.filter { session.connectedPeers.contains($0) }
        } else {
            targets = session.connectedPeers
        }
        guard !targets.isEmpty else { return }
        guard let data = try? WireCodec.encode(message) else { return }

        do {
            try session.send(data, toPeers: targets, with: reliable ? .reliable : .unreliable)
        } catch {
            // Transient send errors are expected on unreliable frames or disconnects
        }
    }
}

extension MultipeerTransport: MCSessionDelegate {
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        let name = peerID.displayName
        Task { @MainActor [weak self] in
            guard let self else { return }
            switch state {
            case .connected:
                self.peerMap[name] = peerID
                self.delegate?.transport(self, didConnectPeer: name)
            case .notConnected:
                self.peerMap.removeValue(forKey: name)
                self.delegate?.transport(self, didDisconnectPeer: name)
            case .connecting:
                break
            @unknown default:
                break
            }
        }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        guard let message = try? WireCodec.decode(data) else { return }
        let name = peerID.displayName
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.delegate?.transport(self, didReceive: message, from: name)
        }
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

extension MultipeerTransport: MCNearbyServiceAdvertiserDelegate {
    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        // Auto-accept all local Wobble Boat peers for kid-friendly zero-prompt pairing
        invitationHandler(true, session)
    }

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {}
}

extension MultipeerTransport: MCNearbyServiceBrowserDelegate {
    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        // Deterministic tie-breaker: only the lexicographically smaller peerID sends the invite
        guard mcPeerID.displayName < peerID.displayName else { return }
        guard !session.connectedPeers.contains(peerID) else { return }
        browser.invitePeer(peerID, to: session, withContext: nil, timeout: 10)
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {}
    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {}
}
