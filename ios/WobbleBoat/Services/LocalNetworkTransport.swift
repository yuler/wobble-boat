import Foundation
import Network
import WobbleBoatCore

@MainActor
protocol LocalNetworkTransportDelegate: AnyObject {
    func transport(_ transport: LocalNetworkTransport, didConnectPeer peerID: String)
    func transport(_ transport: LocalNetworkTransport, didDisconnectPeer peerID: String)
    func transport(_ transport: LocalNetworkTransport, didReceive message: WireMessage, from peerID: String)
}

/// LAN-first local transport using Apple's Network.framework (Bonjour _wobble-boat._tcp
/// with TCP_NODELAY and includePeerToPeer = true for zero-router fallback).
/// Uses 4-byte big-endian length-prefixed framing for deterministic message boundaries.
final class LocalNetworkTransport {
    static let serviceType = "_wobble-boat._tcp"

    let localPeerID: String
    weak var delegate: LocalNetworkTransportDelegate?

    private let queue = DispatchQueue(label: "cc.yuler.wobbleboat.network", qos: .userInteractive)
    private var listener: NWListener?
    private var browser: NWBrowser?
    private var connections: [String: NWConnection] = [:]
    private var pendingInbound: [ObjectIdentifier: NWConnection] = [:]
    private var isStarted = false

    init(localPeerID: String) {
        self.localPeerID = localPeerID
    }

    var connectedPeerIDs: [String] {
        queue.sync { Array(connections.keys) }
    }

    func start() {
        queue.async { [weak self] in
            guard let self, !self.isStarted else { return }
            self.isStarted = true
            self.startListener()
            self.startBrowser()
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self, self.isStarted else { return }
            self.isStarted = false
            self.listener?.cancel()
            self.browser?.cancel()
            self.listener = nil
            self.browser = nil
            for conn in self.connections.values { conn.cancel() }
            for conn in self.pendingInbound.values { conn.cancel() }
            self.connections.removeAll()
            self.pendingInbound.removeAll()
        }
    }

    func send(_ message: WireMessage, to peerIDs: [String]? = nil) {
        guard let payload = try? WireCodec.encode(message) else { return }
        let frame = Self.makeFrame(payload)

        queue.async { [weak self] in
            guard let self else { return }
            let targets: [NWConnection]
            if let peerIDs {
                targets = peerIDs.compactMap { self.connections[$0] }
            } else {
                targets = Array(self.connections.values)
            }
            for conn in targets {
                conn.send(content: frame, completion: .contentProcessed { _ in })
            }
        }
    }

    // MARK: - Listener & Browser

    private func makeParameters() -> NWParameters {
        let tcpOptions = NWProtocolTCP.Options()
        tcpOptions.noDelay = true
        tcpOptions.enableKeepalive = true
        tcpOptions.keepaliveIdle = 4

        let params = NWParameters(tls: nil, tcp: tcpOptions)
        params.includePeerToPeer = true
        return params
    }

    private func startListener() {
        do {
            let listener = try NWListener(using: makeParameters())
            listener.service = NWListener.Service(name: localPeerID, type: Self.serviceType)
            listener.newConnectionHandler = { [weak self] connection in
                self?.handleInboundConnection(connection)
            }
            listener.start(queue: queue)
            self.listener = listener
        } catch {
            // Will retry on next app launch if local network permission was denied
        }
    }

    private func startBrowser() {
        let params = NWParameters()
        params.includePeerToPeer = true
        let browser = NWBrowser(for: .bonjour(type: Self.serviceType, domain: nil), using: params)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            self?.handleBrowseResults(results)
        }
        browser.start(queue: queue)
        self.browser = browser
    }

    private func handleBrowseResults(_ results: Set<NWBrowser.Result>) {
        for result in results {
            guard case let .service(name, _, _, _) = result.endpoint else { continue }
            guard name != localPeerID else { continue }
            // Deterministic tie-breaker: only the lexicographically smaller peerID initiates TCP connect
            guard localPeerID < name else { continue }
            guard connections[name] == nil else { continue }

            let conn = NWConnection(to: result.endpoint, using: makeParameters())
            registerConnection(conn, knownPeerID: name)
        }
    }

    private func handleInboundConnection(_ conn: NWConnection) {
        let key = ObjectIdentifier(conn)
        pendingInbound[key] = conn
        conn.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.receiveNextFrame(on: conn, peerID: nil)
            case .failed, .cancelled:
                self.pendingInbound.removeValue(forKey: key)
                self.cleanupDisconnected(conn)
            default:
                break
            }
        }
        conn.start(queue: queue)
    }

    private func registerConnection(_ conn: NWConnection, knownPeerID: String) {
        connections[knownPeerID] = conn
        conn.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                Task { @MainActor in
                    self.delegate?.transport(self, didConnectPeer: knownPeerID)
                }
                self.receiveNextFrame(on: conn, peerID: knownPeerID)
            case .failed, .cancelled:
                if self.connections[knownPeerID] === conn {
                    self.connections.removeValue(forKey: knownPeerID)
                    Task { @MainActor in
                        self.delegate?.transport(self, didDisconnectPeer: knownPeerID)
                    }
                }
            default:
                break
            }
        }
        conn.start(queue: queue)
    }

    private func cleanupDisconnected(_ conn: NWConnection) {
        if let entry = connections.first(where: { $0.value === conn }) {
            connections.removeValue(forKey: entry.key)
            Task { @MainActor in
                self.delegate?.transport(self, didDisconnectPeer: entry.key)
            }
        }
    }

    // MARK: - Length-Prefixed Framing

    private static func makeFrame(_ payload: Data) -> Data {
        var length = UInt32(payload.count).bigEndian
        var frame = Data(bytes: &length, count: 4)
        frame.append(payload)
        return frame
    }

    private func receiveNextFrame(on conn: NWConnection, peerID: String?) {
        conn.receive(minimumIncompleteLength: 4, maximumLength: 4) { [weak self] headerData, _, isComplete, error in
            guard let self else { return }
            if error != nil || isComplete || headerData == nil || headerData!.count < 4 {
                conn.cancel()
                self.cleanupDisconnected(conn)
                return
            }

            let length = headerData!.withUnsafeBytes { ptr -> Int in
                Int(UInt32(bigEndian: ptr.load(as: UInt32.self)))
            }
            guard length > 0 && length < 2_000_000 else {
                conn.cancel()
                self.cleanupDisconnected(conn)
                return
            }

            conn.receive(minimumIncompleteLength: length, maximumLength: length) { [weak self] bodyData, _, bodyComplete, bodyError in
                guard let self else { return }
                if bodyError != nil || bodyComplete || bodyData == nil {
                    conn.cancel()
                    self.cleanupDisconnected(conn)
                    return
                }

                var resolvedPeerID = peerID
                if let message = try? WireCodec.decode(bodyData!) {
                    if resolvedPeerID == nil, case let .hello(remoteID, _, _) = message {
                        resolvedPeerID = remoteID
                        self.pendingInbound.removeValue(forKey: ObjectIdentifier(conn))
                        self.connections[remoteID] = conn
                        Task { @MainActor in
                            self.delegate?.transport(self, didConnectPeer: remoteID)
                            self.delegate?.transport(self, didReceive: message, from: remoteID)
                        }
                    } else if let sender = resolvedPeerID {
                        Task { @MainActor in
                            self.delegate?.transport(self, didReceive: message, from: sender)
                        }
                    }
                }

                self.receiveNextFrame(on: conn, peerID: resolvedPeerID)
            }
        }
    }
}
