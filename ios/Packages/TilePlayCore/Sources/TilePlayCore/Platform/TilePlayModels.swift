import Foundation

/// Physical Apple device form factor participating in a TilePlay session.
public enum DeviceFormFactor: String, Codable, Sendable, Equatable {
    case iPad
    case iPhone
    case appleWatch
}

/// Which viewport slice an iPad renders.
/// Decoupled from `hostPeerID` so swapping Left <-> Right never migrates simulation authority.
public enum ScreenSlot: String, Codable, Sendable, Equatable {
    case single
    case left
    case right

    public var label: String {
        switch self {
        case .single: return "单屏"
        case .left: return "左屏"
        case .right: return "右屏"
        }
    }
}

/// Built-in and future games hosted inside the TilePlay (拼屏玩) Game Box.
public enum GameID: String, Codable, Sendable, Equatable, CaseIterable, Identifiable {
    case wobbleBoat

    public var id: String { rawValue }
}

/// Motion & touch capabilities a game role can request from iPhone, Apple Watch, or iPad.
public enum MotionCapability: String, Codable, Sendable, Equatable {
    /// 1D roll/tilt gravity steering (-1...1)
    case gravity1D
    /// 2D roll+pitch gravity sensing (x: -1...1, y: -1...1)
    case gravity2D
    /// Accelerometer shake peak impulse
    case shakeImpulse
    /// Direct tap / pedal action button
    case tapAction
}

/// Declarative controller role exposed by a game so iPhone & Apple Watch UI adapt automatically.
public struct ControllerRoleSpec: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let systemImage: String
    public let accentName: String
    /// If true, only one controller holds this role at a time; newcomers take over and demote the previous holder.
    public let isExclusive: Bool
    /// Preferred default role for Apple Watch when it connects.
    public let watchPreferred: Bool
    public let capabilities: [MotionCapability]

    public init(
        id: String,
        title: String,
        subtitle: String,
        systemImage: String,
        accentName: String,
        isExclusive: Bool,
        watchPreferred: Bool = false,
        capabilities: [MotionCapability]
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.accentName = accentName
        self.isExclusive = isExclusive
        self.watchPreferred = watchPreferred
        self.capabilities = capabilities
    }
}

/// Metadata describing a game inside the TilePlay Game Hub.
public struct GameDescriptor: Codable, Sendable, Equatable, Identifiable {
    public let id: GameID
    public let title: String
    public let englishTitle: String
    public let icon: String
    public let summary: String
    public let badge: String
    public let supportsSingleIPad: Bool
    public let supportsDualIPad: Bool
    public let roles: [ControllerRoleSpec]

    public init(
        id: GameID,
        title: String,
        englishTitle: String,
        icon: String,
        summary: String,
        badge: String,
        supportsSingleIPad: Bool = true,
        supportsDualIPad: Bool = true,
        roles: [ControllerRoleSpec]
    ) {
        self.id = id
        self.title = title
        self.englishTitle = englishTitle
        self.icon = icon
        self.summary = summary
        self.badge = badge
        self.supportsSingleIPad = supportsSingleIPad
        self.supportsDualIPad = supportsDualIPad
        self.roles = roles
    }

    public func role(id: String) -> ControllerRoleSpec? {
        roles.first { $0.id == id }
    }

    public var watchDefaultRole: ControllerRoleSpec? {
        roles.first { $0.watchPreferred } ?? roles.first
    }

    public var fallbackDemotionRole: ControllerRoleSpec? {
        roles.first { !$0.isExclusive } ?? roles.last
    }
}

/// Canonical registry of all games in TilePlay (拼屏玩).
public enum GameCatalog {
    public static let wobbleBoatSteerRoleID = "steer"
    public static let wobbleBoatWindRoleID = "wind"

    public static let wobbleBoat = GameDescriptor(
        id: .wobbleBoat,
        title: "摇摇船",
        englishTitle: "Wobble Boat",
        icon: "🚣",
        summary: "双人同舟顺流闯门：倾斜重力控方向，摇晃出风冲过发亮河门。",
        badge: "1~2 台 iPad · 体感合作",
        supportsSingleIPad: true,
        supportsDualIPad: true,
        roles: [
            ControllerRoleSpec(
                id: wobbleBoatSteerRoleID,
                title: "轮舵手",
                subtitle: "重力感应倾斜控方向（支持 iPhone / Apple Watch）",
                systemImage: "steeringwheel",
                accentName: "orange",
                isExclusive: true,
                watchPreferred: true,
                capabilities: [.gravity1D]
            ),
            ControllerRoleSpec(
                id: wobbleBoatWindRoleID,
                title: "副驾驶",
                subtitle: "摇晃出大风，或连点踩船攒力气",
                systemImage: "wind",
                accentName: "cyan",
                isExclusive: false,
                watchPreferred: false,
                capabilities: [.shakeImpulse, .tapAction]
            )
        ]
    )

    public static let all: [GameDescriptor] = [
        wobbleBoat
    ]

    public static func descriptor(for id: GameID) -> GameDescriptor {
        switch id {
        case .wobbleBoat:
            return wobbleBoat
        }
    }
}

/// Discrete action impulses sent by controllers (iPhone, Apple Watch, or iPad touch).
public enum ControllerAction: String, Codable, Sendable, Equatable {
    case shake
    case primaryTap
    case secondaryTap
    case replay
}

/// Unified motion + action input payload shared across all TilePlay games.
public struct ControllerInput: Codable, Sendable, Equatable {
    /// Normalized 1D/2D gravity tilt X (-1.0 ... +1.0). Used for 1D steering roll.
    public var gravityX: Double
    /// Normalized 2D gravity tilt Y (-1.0 ... +1.0). Available for 2D tilt games.
    public var gravityY: Double
    /// Optional discrete impulse (shake, tap, replay).
    public var action: ControllerAction?

    public init(gravityX: Double = 0, gravityY: Double = 0, action: ControllerAction? = nil) {
        self.gravityX = gravityX
        self.gravityY = gravityY
        self.action = action
    }
}

/// Lightweight peer summary included in authoritative host snapshots.
public struct PeerSummary: Codable, Sendable, Equatable, Identifiable {
    public let peerID: String
    public let formFactor: DeviceFormFactor
    public let displayName: String
    public let screenSlot: ScreenSlot?
    public let controllerRoleID: String?

    public var id: String { peerID }

    public init(
        peerID: String,
        formFactor: DeviceFormFactor,
        displayName: String,
        screenSlot: ScreenSlot? = nil,
        controllerRoleID: String? = nil
    ) {
        self.peerID = peerID
        self.formFactor = formFactor
        self.displayName = displayName
        self.screenSlot = screenSlot
        self.controllerRoleID = controllerRoleID
    }
}

/// Authoritative platform-level snapshot broadcast by the single elected Host iPad.
public struct SessionStateSnapshot: Codable, Sendable, Equatable {
    public var hostPeerID: String
    public var leftPeerID: String?
    public var rightPeerID: String?
    public var activeGame: GameID?
    public var peers: [PeerSummary]
    public var wobbleBoat: GameSnapshot?

    public var isDualScreen: Bool {
        leftPeerID != nil && rightPeerID != nil && leftPeerID != rightPeerID
    }

    public func screenSlot(for peerID: String) -> ScreenSlot {
        guard isDualScreen else { return .single }
        if peerID == leftPeerID { return .left }
        if peerID == rightPeerID { return .right }
        return .single
    }

    public init(
        hostPeerID: String,
        leftPeerID: String? = nil,
        rightPeerID: String? = nil,
        activeGame: GameID? = nil,
        peers: [PeerSummary] = [],
        wobbleBoat: GameSnapshot? = nil
    ) {
        self.hostPeerID = hostPeerID
        self.leftPeerID = leftPeerID
        self.rightPeerID = rightPeerID
        self.activeGame = activeGame
        self.peers = peers
        self.wobbleBoat = wobbleBoat
    }
}
