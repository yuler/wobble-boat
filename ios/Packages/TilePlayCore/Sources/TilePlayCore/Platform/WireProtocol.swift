import Foundation

/// Game-specific commands for Wobble Boat inside TilePlay.
public enum WobbleBoatCommand: Codable, Sendable, Equatable {
    case selectLevel(index: Int)
    case selectTheme(theme: RiverTheme)
    case requestReplay(peerID: String, nextLevel: Bool)
}

/// Wire messages sent over local Network.framework (LAN-first Bonjour `_tileplay._tcp`)
/// and bridged for Apple Watch via its paired iPhone.
public enum WireMessage: Codable, Sendable, Equatable {
    /// Initial handshake exchanged upon TCP connection.
    case hello(peerID: String, formFactor: DeviceFormFactor, displayName: String, hasActiveGame: Bool)

    /// Either iPad requests the Host to swap Left <-> Right screen slots.
    case swapScreens

    /// Switch active game from the Game Hub (`nil` returns all devices to the Game Hub).
    case selectGame(gameID: GameID?)

    /// Controller chooses or switches its role within the active game.
    case selectControllerRole(peerID: String, roleID: String?)

    /// Apple Watch joined / left via its paired iPhone.
    case watchJoined(watchPeerID: String, viaPhonePeerID: String)
    case watchLeft(watchPeerID: String)

    /// Unified motion/gravity + action input from iPhone, Apple Watch, or secondary iPad.
    case controllerInput(peerID: String, input: ControllerInput)

    /// Wobble Boat-specific commands (level, theme, replay).
    case wobbleBoatCommand(WobbleBoatCommand)

    /// Single authoritative snapshot broadcast by the Host iPad to all connected peers.
    case sessionSnapshot(SessionStateSnapshot)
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
