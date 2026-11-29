import Foundation

/// Wire messages sent between devices over Multipeer Connectivity.
public enum WireMessage: Codable, Sendable, Equatable {
    /// Sent upon connecting so peers know each other's device type and desired state.
    case hello(peerID: String, formFactor: DeviceFormFactor, displayName: String)

    /// iPad declares "我在左边" with a timestamp for tie-breaking.
    case claimLeftIPad(peerID: String, timestamp: TimeInterval)

    /// Host iPad tells another iPad its assigned role.
    case assignIPadRole(targetPeerID: String, role: IPadRole)

    /// iPhone requests to be Steer or Wind.
    case selectControllerRole(peerID: String, role: ControllerRole)

    /// Host notifies an iPhone of its authoritative role (e.g. when demoted from steer to wind).
    case assignControllerRole(targetPeerID: String, role: ControllerRole)

    /// Continuous steer tilt (-1.0 = up/leftbank, 0.0 = straight, +1.0 = down/rightbank).
    case steerInput(peerID: String, value: Double)

    /// Wind controller shook (or iPad fallback wind was tapped).
    case windShake(peerID: String)

    /// Request to start a fresh river run (from right iPad "再来", or wind shake on shore).
    case requestReplay(peerID: String)

    /// Authoritative game state snapshot from Left Host iPad.
    case stateSnapshot(GameSnapshot)
}

public enum WireCodec {
    private static let encoder: JSONEncoder = {
        let enc = JSONEncoder()
        return enc
    }()

    private static let decoder: JSONDecoder = {
        let dec = JSONDecoder()
        return dec
    }()

    public static func encode(_ message: WireMessage) throws -> Data {
        try encoder.encode(message)
    }

    public static func decode(_ data: Data) throws -> WireMessage {
        try decoder.decode(WireMessage.self, from: data)
    }
}
