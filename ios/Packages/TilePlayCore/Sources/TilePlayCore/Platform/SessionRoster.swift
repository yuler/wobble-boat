import Foundation

/// Pure-Swift session roster with deterministic single-host election and dual-screen L/R layout.
///
/// Why this permanently fixes the dual-left display bug:
/// - Previously, every iPad booted with `iPadRole = .leftHost`, and on connect each iPad kept
///   itself on the left while trying to assign the remote peer to `.rightDisplay`, causing both
///   iPads to render the left half simultaneously.
/// - Now, `reconcileDisplayLayout()` deterministically elects ONE `hostPeerID` (preserving an
///   already-playing host if another iPad joins mid-game, otherwise selecting the smallest `peerID`),
///   and assigns `leftPeerID` and `rightPeerID` strictly to distinct peers.
/// - Swapping Left <-> Right only swaps `leftPeerID` and `rightPeerID` while keeping `hostPeerID`
///   stable, so both screens flip instantly with zero simulation reset or split-brain.
public struct SessionRoster: Sendable, Equatable {
    public struct PeerInfo: Sendable, Equatable {
        public let peerID: String
        public let formFactor: DeviceFormFactor
        public let displayName: String
        public var controllerRoleID: String?

        public init(
            peerID: String,
            formFactor: DeviceFormFactor,
            displayName: String,
            controllerRoleID: String? = nil
        ) {
            self.peerID = peerID
            self.formFactor = formFactor
            self.displayName = displayName
            self.controllerRoleID = controllerRoleID
        }
    }

    public private(set) var localPeerID: String
    public private(set) var localFormFactor: DeviceFormFactor
    public private(set) var peers: [String: PeerInfo] = [:]

    /// Authoritative simulation host among connected iPads (nil if only controllers are connected).
    public private(set) var hostPeerID: String?
    /// Peer assigned to the left half when dual-screen (or sole iPad when single-screen).
    public private(set) var leftPeerID: String?
    /// Peer assigned to the right half when dual-screen (nil when single-screen).
    public private(set) var rightPeerID: String?

    /// Active game selected on the Host (`nil` = Game Hub).
    public var activeGame: GameID?

    public init(localPeerID: String, localFormFactor: DeviceFormFactor, displayName: String) {
        self.localPeerID = localPeerID
        self.localFormFactor = localFormFactor
        self.peers[localPeerID] = PeerInfo(
            peerID: localPeerID,
            formFactor: localFormFactor,
            displayName: displayName,
            controllerRoleID: nil
        )
        reconcileDisplayLayout()
    }

    // MARK: - Derived State

    public var connectedIPads: [PeerInfo] {
        peers.values
            .filter { $0.formFactor == .iPad }
            .sorted { $0.peerID < $1.peerID }
    }

    public var isLocalHost: Bool {
        localFormFactor == .iPad && hostPeerID == localPeerID
    }

    public var isDualScreen: Bool {
        leftPeerID != nil && rightPeerID != nil && leftPeerID != rightPeerID
    }

    public var localScreenSlot: ScreenSlot {
        screenSlot(for: localPeerID)
    }

    public func screenSlot(for peerID: String) -> ScreenSlot {
        guard peers[peerID]?.formFactor == .iPad else { return .single }
        guard isDualScreen else { return .single }
        if peerID == leftPeerID { return .left }
        if peerID == rightPeerID { return .right }
        return .single
    }

    public var activeGameDescriptor: GameDescriptor {
        GameCatalog.descriptor(for: activeGame ?? .wobbleBoat)
    }

    public func activePeerID(forRole roleID: String) -> String? {
        peers.values
            .filter { $0.controllerRoleID == roleID }
            .sorted { $0.peerID < $1.peerID }
            .first?.peerID
    }

    public func peerIDs(forRole roleID: String) -> [String] {
        peers.values
            .filter { $0.controllerRoleID == roleID }
            .map(\.peerID)
            .sorted()
    }

    public var isWatchHoldingPrimaryRole: Bool {
        guard let watchRole = activeGameDescriptor.watchDefaultRole,
              let holderID = activePeerID(forRole: watchRole.id) else {
            return false
        }
        return peers[holderID]?.formFactor == .appleWatch
    }

    public var peerSummaries: [PeerSummary] {
        peers.values
            .sorted { $0.peerID < $1.peerID }
            .map { info in
                PeerSummary(
                    peerID: info.peerID,
                    formFactor: info.formFactor,
                    displayName: info.displayName,
                    screenSlot: info.formFactor == .iPad ? screenSlot(for: info.peerID) : nil,
                    controllerRoleID: info.controllerRoleID
                )
            }
    }

    // MARK: - Peer Lifecycle

    /// Registers a peer and deterministically reconciles Host + Left/Right screen assignment.
    /// Returns an optional auto-assigned controller role for newly joined controllers.
    @discardableResult
    public mutating func registerPeer(
        peerID: String,
        formFactor: DeviceFormFactor,
        displayName: String,
        remoteHasActiveGame: Bool = false
    ) -> String? {
        var info = peers[peerID] ?? PeerInfo(
            peerID: peerID,
            formFactor: formFactor,
            displayName: displayName
        )

        var autoAssignedRole: String?

        if formFactor == .iPhone {
            let desc = activeGameDescriptor
            if info.controllerRoleID == nil,
               let exclusive = desc.roles.first(where: { $0.isExclusive }),
               activePeerID(forRole: exclusive.id) != nil,
               let fallback = desc.fallbackDemotionRole {
                info.controllerRoleID = fallback.id
                autoAssignedRole = fallback.id
            }
        } else if formFactor == .appleWatch {
            if let watchRole = activeGameDescriptor.watchDefaultRole {
                info.controllerRoleID = watchRole.id
                autoAssignedRole = watchRole.id
            }
        }

        peers[peerID] = info

        if formFactor == .iPad {
            reconcileDisplayLayout(
                remotePeerID: peerID,
                remoteHasActiveGame: remoteHasActiveGame
            )
        }

        return autoAssignedRole
    }

    public mutating func removePeer(_ peerID: String) {
        guard peerID != localPeerID else { return }
        let removedWasIPad = peers[peerID]?.formFactor == .iPad
        peers.removeValue(forKey: peerID)
        if removedWasIPad {
            reconcileDisplayLayout()
        }
    }

    // MARK: - Display Layout Arbitration

    /// Swaps which iPad renders `.left` and which renders `.right` without changing `hostPeerID`.
    @discardableResult
    public mutating func swapScreens() -> Bool {
        guard isDualScreen, let currentLeft = leftPeerID, let currentRight = rightPeerID else {
            return false
        }
        leftPeerID = currentRight
        rightPeerID = currentLeft
        return true
    }

    /// Adopts the authoritative layout and roles broadcast by the Host iPad.
    public mutating func applyAuthoritativeSnapshot(_ snapshot: SessionStateSnapshot) {
        hostPeerID = snapshot.hostPeerID
        leftPeerID = snapshot.leftPeerID
        rightPeerID = snapshot.rightPeerID
        activeGame = snapshot.activeGame

        // Merge peer summaries from Host so non-host iPads & iPhones show accurate device badges.
        var merged: [String: PeerInfo] = [:]
        for summary in snapshot.peers {
            merged[summary.peerID] = PeerInfo(
                peerID: summary.peerID,
                formFactor: summary.formFactor,
                displayName: summary.displayName,
                controllerRoleID: summary.controllerRoleID
            )
        }
        if let local = peers[localPeerID], merged[localPeerID] == nil {
            merged[localPeerID] = local
        }
        peers = merged
    }

    private mutating func reconcileDisplayLayout(
        remotePeerID: String? = nil,
        remoteHasActiveGame: Bool = false
    ) {
        let ipads = connectedIPads
        guard !ipads.isEmpty else {
            hostPeerID = nil
            leftPeerID = nil
            rightPeerID = nil
            return
        }

        if ipads.count == 1 {
            let sole = ipads[0].peerID
            hostPeerID = sole
            leftPeerID = sole
            rightPeerID = nil
            return
        }

        // Two (or more) iPads connected: elect ONE deterministic host.
        let ipadIDs = ipads.map(\.peerID)
        let electedHost: String
        if activeGame != nil && !remoteHasActiveGame && ipadIDs.contains(localPeerID) {
            // Local iPad is already running a game while the newcomer is in the Hub: keep local as host.
            electedHost = localPeerID
        } else if remoteHasActiveGame && activeGame == nil, let remote = remotePeerID, ipadIDs.contains(remote) {
            // Remote iPad is already running a game while local is in the Hub: defer to remote as host.
            electedHost = remote
        } else if let existing = hostPeerID, ipadIDs.contains(existing), activeGame != nil {
            electedHost = existing
        } else {
            // Symmetric tie-breaker: lexicographically smallest peerID is ALWAYS the single Host.
            electedHost = ipadIDs[0]
        }

        hostPeerID = electedHost

        let pair = Array(ipadIDs.prefix(2))
        // Preserve user's explicit swapped L/R arrangement if both peers are still present.
        if let l = leftPeerID, let r = rightPeerID, l != r,
           pair.contains(l), pair.contains(r) {
            return
        }

        // Default dual layout: Host on Left, Secondary on Right.
        let secondary = pair.first { $0 != electedHost }
        leftPeerID = electedHost
        rightPeerID = secondary
    }

    // MARK: - Controller Roles

    /// Registers an Apple Watch and assigns it the active game's preferred Watch role,
    /// demoting any previous iPhone holding that exclusive role.
    @discardableResult
    public mutating func registerWatch(watchPeerID: String, displayName: String = "Apple Watch") -> [String: String?] {
        peers[watchPeerID] = PeerInfo(
            peerID: watchPeerID,
            formFactor: .appleWatch,
            displayName: displayName,
            controllerRoleID: nil
        )
        guard let watchRole = activeGameDescriptor.watchDefaultRole else { return [:] }
        return selectControllerRole(peerID: watchPeerID, roleID: watchRole.id)
    }

    @discardableResult
    public mutating func selectControllerRole(peerID: String, roleID: String?) -> [String: String?] {
        guard peers[peerID] != nil else { return [:] }
        var updates: [String: String?] = [:]

        if let roleID,
           let spec = activeGameDescriptor.role(id: roleID),
           spec.isExclusive {
            let demoteRoleID = activeGameDescriptor.fallbackDemotionRole?.id
            for (id, info) in peers where id != peerID && info.controllerRoleID == roleID {
                let nextRole: String? = (info.formFactor == .appleWatch) ? nil : demoteRoleID
                peers[id]?.controllerRoleID = nextRole
                updates[id] = nextRole
            }
        }

        peers[peerID]?.controllerRoleID = roleID
        updates[peerID] = roleID
        return updates
    }
}
