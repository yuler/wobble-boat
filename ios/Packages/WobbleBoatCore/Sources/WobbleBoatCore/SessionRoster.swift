import Foundation

/// Pure-Swift roster manager enforcing all device role rules across iPad, iPhone, and Apple Watch.
public struct SessionRoster: Sendable, Equatable {
    public struct PeerInfo: Sendable, Equatable {
        public let peerID: String
        public let formFactor: DeviceFormFactor
        public let displayName: String
        public var iPadRole: IPadRole
        public var controllerRole: ControllerRole
        public var leftClaimTimestamp: TimeInterval?

        public init(
            peerID: String,
            formFactor: DeviceFormFactor,
            displayName: String,
            iPadRole: IPadRole = .unassigned,
            controllerRole: ControllerRole = .unassigned,
            leftClaimTimestamp: TimeInterval? = nil
        ) {
            self.peerID = peerID
            self.formFactor = formFactor
            self.displayName = displayName
            self.iPadRole = iPadRole
            self.controllerRole = controllerRole
            self.leftClaimTimestamp = leftClaimTimestamp
        }
    }

    public private(set) var localPeerID: String
    public private(set) var localFormFactor: DeviceFormFactor
    public private(set) var peers: [String: PeerInfo] = [:]
    public var hasRiverStarted: Bool = false

    public init(localPeerID: String, localFormFactor: DeviceFormFactor, displayName: String) {
        self.localPeerID = localPeerID
        self.localFormFactor = localFormFactor
        let initialIPadRole: IPadRole = (localFormFactor == .iPad) ? .leftHost : .unassigned
        self.peers[localPeerID] = PeerInfo(
            peerID: localPeerID,
            formFactor: localFormFactor,
            displayName: displayName,
            iPadRole: initialIPadRole,
            controllerRole: .unassigned
        )
    }

    public var connectedIPads: [PeerInfo] {
        peers.values.filter { $0.formFactor == .iPad }.sorted { $0.peerID < $1.peerID }
    }

    public var localIPadRole: IPadRole {
        peers[localPeerID]?.iPadRole ?? .unassigned
    }

    public var isLocalHost: Bool {
        localFormFactor == .iPad && localIPadRole == .leftHost
    }

    public var hasRightIPad: Bool {
        peers.values.contains { $0.formFactor == .iPad && $0.iPadRole == .rightDisplay }
    }

    public var riverDisplayMode: RiverDisplayMode {
        guard localFormFactor == .iPad else { return .singleFull }
        if localIPadRole == .rightDisplay {
            return .dualRight
        }
        return hasRightIPad ? .dualLeft : .singleFull
    }

    public var activeSteerPeerID: String? {
        peers.values.first { $0.controllerRole == .steer }?.peerID
    }

    public var isWatchSteering: Bool {
        guard let steerID = activeSteerPeerID else { return false }
        return peers[steerID]?.formFactor == .appleWatch
    }

    public var activeWindPeerIDs: [String] {
        peers.values
            .filter { $0.controllerRole == .wind }
            .map(\.peerID)
            .sorted()
    }

    // MARK: - Mutations

    @discardableResult
    public mutating func registerPeer(peerID: String, formFactor: DeviceFormFactor, displayName: String) -> (iPadRole: IPadRole?, controllerRole: ControllerRole?) {
        var info = peers[peerID] ?? PeerInfo(peerID: peerID, formFactor: formFactor, displayName: displayName)

        var assignedIPad: IPadRole?
        var assignedController: ControllerRole?

        if formFactor == .iPad {
            if isLocalHost && (hasRiverStarted || connectedIPads.count == 1) {
                info.iPadRole = .rightDisplay
                assignedIPad = .rightDisplay
            }
        } else if formFactor == .iPhone {
            if activeSteerPeerID != nil && info.controllerRole == .unassigned {
                info.controllerRole = .wind
                assignedController = .wind
            }
        } else if formFactor == .appleWatch {
            // Apple Watch opening immediately takes over steer!
            info.controllerRole = .steer
            assignedController = .steer
        }

        peers[peerID] = info
        return (assignedIPad, assignedController)
    }

    /// Registers an Apple Watch and demotes any previous steer iPhone to wind.
    @discardableResult
    public mutating func registerWatchSteer(watchPeerID: String, displayName: String = "Apple Watch") -> [String: ControllerRole] {
        peers[watchPeerID] = PeerInfo(
            peerID: watchPeerID,
            formFactor: .appleWatch,
            displayName: displayName,
            iPadRole: .unassigned,
            controllerRole: .unassigned
        )
        return selectControllerRole(peerID: watchPeerID, role: .steer)
    }

    public mutating func removePeer(_ peerID: String) {
        guard peerID != localPeerID else { return }
        peers.removeValue(forKey: peerID)
    }

    @discardableResult
    public mutating func claimLeftIPad(peerID: String, timestamp: TimeInterval) -> [String: IPadRole] {
        guard var claimant = peers[peerID], claimant.formFactor == .iPad else { return [:] }

        if hasRiverStarted, let existingHost = peers.values.first(where: { $0.formFactor == .iPad && $0.iPadRole == .leftHost }), existingHost.peerID != peerID {
            claimant.iPadRole = .rightDisplay
            peers[peerID] = claimant
            return [peerID: .rightDisplay]
        }

        claimant.leftClaimTimestamp = timestamp
        peers[peerID] = claimant

        let ipads = connectedIPads
        let claimants = ipads.filter { $0.leftClaimTimestamp != nil }

        var result: [String: IPadRole] = [:]
        if claimants.count >= 2 {
            let sorted = claimants.sorted { lhs, rhs in
                let lt = lhs.leftClaimTimestamp ?? .greatestFiniteMagnitude
                let rt = rhs.leftClaimTimestamp ?? .greatestFiniteMagnitude
                if lt == rt { return lhs.peerID < rhs.peerID }
                return lt < rt
            }
            let winnerID = sorted[0].peerID
            for pad in ipads {
                let role: IPadRole = (pad.peerID == winnerID) ? .leftHost : .rightDisplay
                peers[pad.peerID]?.iPadRole = role
                result[pad.peerID] = role
            }
        } else {
            for pad in ipads {
                let role: IPadRole = (pad.peerID == peerID) ? .leftHost : .rightDisplay
                peers[pad.peerID]?.iPadRole = role
                result[pad.peerID] = role
            }
        }
        return result
    }

    public mutating func applyAssignedIPadRole(peerID: String, role: IPadRole) {
        peers[peerID]?.iPadRole = role
    }

    @discardableResult
    public mutating func selectControllerRole(peerID: String, role: ControllerRole) -> [String: ControllerRole] {
        guard peers[peerID] != nil else { return [:] }
        var updates: [String: ControllerRole] = [:]

        if role == .steer {
            for (id, info) in peers where id != peerID && info.controllerRole == .steer {
                if info.formFactor == .appleWatch {
                    peers[id]?.controllerRole = .unassigned
                    updates[id] = .unassigned
                } else {
                    peers[id]?.controllerRole = .wind
                    updates[id] = .wind
                }
            }
        }

        peers[peerID]?.controllerRole = role
        updates[peerID] = role
        return updates
    }
}
