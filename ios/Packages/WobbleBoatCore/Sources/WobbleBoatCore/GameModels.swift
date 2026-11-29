import Foundation

public enum DeviceFormFactor: String, Codable, Sendable, Equatable {
    case iPad
    case iPhone
    case appleWatch
}

public enum IPadRole: String, Codable, Sendable, Equatable {
    case unassigned
    case leftHost
    case rightDisplay
}

public enum ControllerRole: String, Codable, Sendable, Equatable {
    case unassigned
    case steer
    case wind
}

public enum RiverDisplayMode: String, Codable, Sendable, Equatable {
    case singleFull
    case dualLeft
    case dualRight
}

public enum RiverTheme: String, Codable, Sendable, Equatable, CaseIterable, Identifiable {
    case storybook
    case origami
    case woodtoy

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .storybook: return "阳光绘本"
        case .origami: return "折纸手工"
        case .woodtoy: return "木质积木"
        }
    }
}

public enum GateStatus: String, Codable, Sendable, Equatable {
    case upcoming
    case glowing
    case passed
    case missed
}

public struct RiverGate: Codable, Sendable, Equatable, Identifiable {
    public let id: Int
    public let x: Double
    public let centerY: Double
    public let width: Double
    public var status: GateStatus

    public init(id: Int, x: Double, centerY: Double, width: Double, status: GateStatus = .upcoming) {
        self.id = id
        self.x = x
        self.centerY = centerY
        self.width = width
        self.status = status
    }

    public func contains(y: Double, tolerance: Double = 0.025) -> Bool {
        let half = (width * 0.5) + tolerance
        return abs(y - centerY) <= half
    }
}

public struct RiverRock: Codable, Sendable, Equatable, Identifiable {
    public let id: Int
    public let x: Double
    public let y: Double
    /// Radius normalized to river height (e.g. 0.052 ... 0.068)
    public let radius: Double

    public init(id: Int, x: Double, y: Double, radius: Double) {
        self.id = id
        self.x = x
        self.y = y
        self.radius = radius
    }
}

public struct WakePoint: Codable, Sendable, Equatable {
    public let x: Double
    public let y: Double
    public let intensity: Double

    public init(x: Double, y: Double, intensity: Double) {
        self.x = x
        self.y = y
        self.intensity = intensity
    }
}

public struct WindGaugeState: Codable, Sendable, Equatable {
    /// 0.0 (empty, just shook) to 1.0 (full, ready to shake)
    public var charge: Double
    /// Tap-to-charge power meter (0.0 ... 1.0) for co-pilot pedaling/tapping
    public var tapPower: Double
    /// Increments whenever a shake happened during cooldown (triggers small wiggle only)
    public var smallWiggleCount: Int
    /// Increments whenever a valid gust fired
    public var gustCount: Int
    /// Increments whenever a tap-charge happened
    public var tapCount: Int

    public init(
        charge: Double = 1.0,
        tapPower: Double = 0.0,
        smallWiggleCount: Int = 0,
        gustCount: Int = 0,
        tapCount: Int = 0
    ) {
        self.charge = charge
        self.tapPower = tapPower
        self.smallWiggleCount = smallWiggleCount
        self.gustCount = gustCount
        self.tapCount = tapCount
    }

    public var isReady: Bool {
        charge >= 0.999
    }
}

public enum GamePhase: String, Codable, Sendable, Equatable {
    case sailing
    case arrived
}

public enum GameEventKind: String, Codable, Sendable, Equatable {
    case gateGlowStarted
    case gatePassed
    case gustFired
    case paddleTapped
    case rockHit
    case shoreArrived
}

public struct GameEvent: Codable, Sendable, Equatable {
    public let sequence: Int
    public let kind: GameEventKind
    public let intensity: Double

    public init(sequence: Int, kind: GameEventKind, intensity: Double = 1.0) {
        self.sequence = sequence
        self.kind = kind
        self.intensity = intensity
    }
}

/// Authoritative snapshot broadcast from Left Host iPad to Right iPad, iPhones, and (via paired iPhone) Apple Watch.
public struct GameSnapshot: Codable, Sendable, Equatable {
    public var runID: Int
    public var levelIndex: Int
    public var theme: RiverTheme
    public var phase: GamePhase
    public var isPaused: Bool
    public var isDualScreen: Bool

    public var elapsedTime: Double
    public var shoreElapsedTime: Double

    /// Boat world position. Viewport spans [cameraX, cameraX + RiverConstants.viewportWidth].
    public var boatX: Double
    public var boatY: Double
    /// Boat heading angle in radians (-maxHeading ... +maxHeading), 0 = straight right.
    public var boatHeading: Double
    /// Current forward speed in world units/sec.
    public var boatSpeed: Double
    /// Active surge energy (0...2.5), decays over time.
    public var surgeEnergy: Double
    /// Whether the boat is paused in front of a glowing gate waiting for wind.
    public var isWaitingAtGate: Bool

    public var cameraX: Double
    /// Camera shake energy (0...1) when bumping a rock.
    public var cameraShake: Double
    public var shoreX: Double
    public var gates: [RiverGate]
    public var rocks: [RiverRock]
    public var gatesPassed: Int
    public var rockHits: Int
    public var wake: [WakePoint]

    /// Latest steer input (-1...1) for bobblehead tilt feedback.
    public var steerInput: Double
    /// Timestamp (elapsedTime) of the most recent valid gust/paddle for bobblehead nod.
    public var lastGustTime: Double
    /// Stacked gust count in the current burst.
    public var activeGustStack: Int

    /// Per-peer wind/co-pilot states keyed by peerID (plus "ipad-fallback").
    public var windStates: [String: WindGaugeState]

    /// Active peer assignments so all devices know roles and fallback visibility.
    public var steerPeerID: String?
    public var isWatchSteering: Bool
    public var windPeerIDs: [String]

    /// Monotonic event for haptics & audio triggers.
    public var latestEvent: GameEvent?

    public init(
        runID: Int = 1,
        levelIndex: Int = 0,
        theme: RiverTheme = .storybook,
        phase: GamePhase = .sailing,
        isPaused: Bool = false,
        isDualScreen: Bool = false,
        elapsedTime: Double = 0,
        shoreElapsedTime: Double = 0,
        boatX: Double = RiverConstants.boatStartX,
        boatY: Double = 0.5,
        boatHeading: Double = 0,
        boatSpeed: Double = RiverConstants.baseDriftSpeed,
        surgeEnergy: Double = 0,
        isWaitingAtGate: Bool = false,
        cameraX: Double = 0,
        cameraShake: Double = 0,
        shoreX: Double = 7.2,
        gates: [RiverGate] = [],
        rocks: [RiverRock] = [],
        gatesPassed: Int = 0,
        rockHits: Int = 0,
        wake: [WakePoint] = [],
        steerInput: Double = 0,
        lastGustTime: Double = -10,
        activeGustStack: Int = 0,
        windStates: [String: WindGaugeState] = [:],
        steerPeerID: String? = nil,
        isWatchSteering: Bool = false,
        windPeerIDs: [String] = [],
        latestEvent: GameEvent? = nil
    ) {
        self.runID = runID
        self.levelIndex = levelIndex
        self.theme = theme
        self.phase = phase
        self.isPaused = isPaused
        self.isDualScreen = isDualScreen
        self.elapsedTime = elapsedTime
        self.shoreElapsedTime = shoreElapsedTime
        self.boatX = boatX
        self.boatY = boatY
        self.boatHeading = boatHeading
        self.boatSpeed = boatSpeed
        self.surgeEnergy = surgeEnergy
        self.isWaitingAtGate = isWaitingAtGate
        self.cameraX = cameraX
        self.cameraShake = cameraShake
        self.shoreX = shoreX
        self.gates = gates
        self.rocks = rocks
        self.gatesPassed = gatesPassed
        self.rockHits = rockHits
        self.wake = wake
        self.steerInput = steerInput
        self.lastGustTime = lastGustTime
        self.activeGustStack = activeGustStack
        self.windStates = windStates
        self.steerPeerID = steerPeerID
        self.isWatchSteering = isWatchSteering
        self.windPeerIDs = windPeerIDs
        self.latestEvent = latestEvent
    }

    public var currentLevel: RiverLevelSpec {
        LevelCatalog.level(at: levelIndex)
    }

    public var needsSteerFallback: Bool {
        steerPeerID == nil
    }

    public var needsWindFallback: Bool {
        windPeerIDs.isEmpty
    }

    public var celebrationDuration: Double {
        switch gatesPassed {
        case 0: return 2.5
        case 1: return 4.5
        case 2: return 6.5
        default: return 9.0
        }
    }
}

public enum RiverConstants {
    public static let viewportWidth: Double = 2.0
    public static let halfViewportWidth: Double = 1.0

    public static let boatStartX: Double = 0.55
    public static let boatHomeScreenX: Double = 0.55

    public static let minRiverY: Double = 0.13
    public static let maxRiverY: Double = 0.87

    /// Kid-friendly slower base drift speed (scaled by each level's speedMultiplier)
    public static let baseDriftSpeed: Double = 0.095
    public static let maxHeadingRadians: Double = 0.58
    public static let lateralSpeedFactor: Double = 0.42

    public static let gateGlowDistance: Double = 0.80
    public static let gateWaitDistance: Double = 0.28
    public static let gateFirstDualWidth: Double = 0.35

    public static let windCooldownSeconds: Double = 1.0
    public static let fallbackWindPeerID: String = "ipad-fallback"
}
