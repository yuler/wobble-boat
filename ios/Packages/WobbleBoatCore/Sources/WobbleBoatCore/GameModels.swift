import Foundation

public enum DeviceFormFactor: String, Codable, Sendable, Equatable {
    case iPad
    case iPhone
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
    /// Increments whenever a shake happened during cooldown (triggers small wiggle only)
    public var smallWiggleCount: Int
    /// Increments whenever a valid gust fired
    public var gustCount: Int

    public init(charge: Double = 1.0, smallWiggleCount: Int = 0, gustCount: Int = 0) {
        self.charge = charge
        self.smallWiggleCount = smallWiggleCount
        self.gustCount = gustCount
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

/// Authoritative snapshot broadcast from Left Host iPad to Right iPad and iPhones.
public struct GameSnapshot: Codable, Sendable, Equatable {
    public var runID: Int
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
    /// Active surge energy (0...2+), decays over time.
    public var surgeEnergy: Double
    /// Whether the boat is paused in front of a glowing gate waiting for wind.
    public var isWaitingAtGate: Bool

    public var cameraX: Double
    public var shoreX: Double
    public var gates: [RiverGate]
    public var gatesPassed: Int
    public var wake: [WakePoint]

    /// Latest steer input (-1...1) for bobblehead tilt feedback.
    public var steerInput: Double
    /// Timestamp (elapsedTime) of the most recent valid gust for bobblehead nod & wind animation.
    public var lastGustTime: Double
    /// Stacked gust count in the current burst.
    public var activeGustStack: Int

    /// Per-peer wind refill states keyed by peerID (plus "ipad-fallback").
    public var windStates: [String: WindGaugeState]

    /// Active peer assignments so all devices know roles and fallback visibility.
    public var steerPeerID: String?
    public var windPeerIDs: [String]

    /// Monotonic event for haptics & audio triggers.
    public var latestEvent: GameEvent?

    public init(
        runID: Int = 1,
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
        shoreX: Double = RiverConstants.shoreX,
        gates: [RiverGate] = [],
        gatesPassed: Int = 0,
        wake: [WakePoint] = [],
        steerInput: Double = 0,
        lastGustTime: Double = -10,
        activeGustStack: Int = 0,
        windStates: [String: WindGaugeState] = [:],
        steerPeerID: String? = nil,
        windPeerIDs: [String] = [],
        latestEvent: GameEvent? = nil
    ) {
        self.runID = runID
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
        self.shoreX = shoreX
        self.gates = gates
        self.gatesPassed = gatesPassed
        self.wake = wake
        self.steerInput = steerInput
        self.lastGustTime = lastGustTime
        self.activeGustStack = activeGustStack
        self.windStates = windStates
        self.steerPeerID = steerPeerID
        self.windPeerIDs = windPeerIDs
        self.latestEvent = latestEvent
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
    /// Total river viewport width across both iPads (Left = [0, 1], Right = [1, 2]).
    public static let viewportWidth: Double = 2.0
    public static let halfViewportWidth: Double = 1.0

    public static let boatStartX: Double = 0.55
    public static let boatHomeScreenX: Double = 0.55
    public static let shoreX: Double = 8.4

    public static let minRiverY: Double = 0.13
    public static let maxRiverY: Double = 0.87

    public static let baseDriftSpeed: Double = 0.125
    public static let maxHeadingRadians: Double = 0.58 // ~33 degrees
    public static let lateralSpeedFactor: Double = 0.42

    public static let gateGlowDistance: Double = 0.80
    public static let gateWaitDistance: Double = 0.28
    public static let gateNormalWidth: Double = 0.24
    public static let gateFirstDualWidth: Double = 0.34

    public static let windCooldownSeconds: Double = 1.0
    public static let fallbackWindPeerID: String = "ipad-fallback"
}
