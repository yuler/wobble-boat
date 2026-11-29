import Foundation

/// Wire messages sent over local Network.framework (LAN-first Bonjour TCP) and forwarded for Apple Watch.
public enum WireMessage: Codable, Sendable, Equatable {
    case hello(peerID: String, formFactor: DeviceFormFactor, displayName: String)

    case claimLeftIPad(peerID: String, timestamp: TimeInterval)
    case assignIPadRole(targetPeerID: String, role: IPadRole)

    case selectControllerRole(peerID: String, role: ControllerRole)
    case assignControllerRole(targetPeerID: String, role: ControllerRole)

    /// Apple Watch joined / left via its paired iPhone.
    case watchJoined(watchPeerID: String, viaPhonePeerID: String)
    case watchLeft(watchPeerID: String)

    /// Continuous steer tilt (-1.0 = up/leftbank, 0.0 = straight, +1.0 = down/rightbank).
    case steerInput(peerID: String, value: Double)

    /// Co-pilot shook phone for a full gust.
    case windShake(peerID: String)

    /// Co-pilot tapped the pedal/power button to charge effort (+34% per tap, bursts at 100%).
    case copilotTap(peerID: String)

    /// Level & visual theme controls (synced across both iPads).
    case selectLevel(index: Int)
    case selectTheme(theme: RiverTheme)
    case requestReplay(peerID: String, nextLevel: Bool)

    /// Authoritative snapshot from Left Host iPad.
    case stateSnapshot(GameSnapshot)
}

public enum WireCodec {
    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()

    public static func encode(_ message: WireMessage) throws -> Data {
        try encoder.encode(message)
    }

    public static func decode(_ data: Data) throws -> WireMessage {
        try decoder.decode(WireMessage.self, from: data)
    }
}
