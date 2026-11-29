import Foundation
import Observation
import SwiftUI
import UIKit
import WobbleBoatCore

@MainActor
@Observable
final class AppCoordinator {
    let formFactor: DeviceFormFactor
    let localPeerID: String
    let displayName: String

    private(set) var roster: SessionRoster
    private(set) var snapshot: GameSnapshot
    private(set) var connectedPeerCount: Int = 0
    private(set) var localControllerRole: ControllerRole = .unassigned
    private(set) var localSteerTilt: Double = 0
    private(set) var localWindWiggleTick: Int = 0
    private(set) var localWindBurstTick: Int = 0
    private(set) var hasPairedDualOnce: Bool = false

    private let engine: RiverSimulationEngine
    private let transport: MultipeerTransport
    private let motion = MotionController()
    private let haptics = HapticsManager()
    private let sound = SoundEngine()

    private var simTimer: Timer?
    private var lastFrameDate: Date = .now
    private var lastBroadcastDate: Date = .distantPast
    private var lastHandledEventSequence: Int = 0
    private var lastObservedWiggleCount: Int = 0
    private var lastObservedGustCount: Int = 0

    init() {
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        self.formFactor = isPad ? .iPad : .iPhone
        let shortID = String(UUID().uuidString.prefix(6))
        self.displayName = UIDevice.current.name
        self.localPeerID = "\(isPad ? "iPad" : "iPhone")-\(shortID)"

        self.roster = SessionRoster(
            localPeerID: localPeerID,
            localFormFactor: formFactor,
            displayName: displayName
        )
        self.engine = RiverSimulationEngine(
            seed: UInt64(Date().timeIntervalSince1970 * 1000) & 0xFFFF_FFFF,
            isDualScreen: false,
            isFirstDualRun: false
        )
        self.snapshot = engine.snapshot
        self.transport = MultipeerTransport(localPeerIDString: localPeerID)

        self.transport.delegate = self
        self.motion.onSteerTilt = { [weak self] value in
            self?.sendSteerInput(value)
        }
        self.motion.onWindShake = { [weak self] in
            self?.sendWindShake()
        }

        transport.start()
        if isPad {
            startHostLoopIfNeeded()
        }
    }

    // MARK: - Derived UI State

    var riverDisplayMode: RiverDisplayMode {
        roster.riverDisplayMode
    }

    var isDualIPadLobbyVisible: Bool {
        formFactor == .iPad && roster.connectedIPads.count >= 2 && !roster.hasRiverStarted
    }

    var localWindGauge: WindGaugeState {
        snapshot.windStates[localPeerID] ?? WindGaugeState()
    }

    var fallbackWindGauge: WindGaugeState {
        snapshot.windStates[RiverConstants.fallbackWindPeerID] ?? WindGaugeState()
    }

    // MARK: - Scene Phase (Lock Screen / Background)

    func handleScenePhaseChange(_ newPhase: ScenePhase) {
        if roster.isLocalHost {
            let shouldPause = (newPhase != .active)
            engine.setPaused(shouldPause)
            snapshot = engine.snapshot
            broadcastSnapshot(reliable: true)
        }
    }

    // MARK: - iPad Actions

    func claimLeftIPad() {
        guard formFactor == .iPad else { return }
        let now = Date().timeIntervalSinceReferenceDate
        let assignments = roster.claimLeftIPad(peerID: localPeerID, timestamp: now)
        transport.send(.claimLeftIPad(peerID: localPeerID, timestamp: now), reliable: true)

        applyIPadAssignments(assignments)
    }

    func startDualRiverRun() {
        guard roster.isLocalHost else { return }
        roster.hasRiverStarted = true
        let isFirstDual = !hasPairedDualOnce && roster.hasRightIPad
        if isFirstDual {
            hasPairedDualOnce = true
        }
        engine.startNewRun(isDualScreen: roster.hasRightIPad, isFirstDualRun: isFirstDual)
        syncRosterIntoEngine()
        snapshot = engine.snapshot
        broadcastSnapshot(reliable: true)
    }

    func requestReplay() {
        if roster.isLocalHost {
            roster.hasRiverStarted = true
            engine.startNewRun(isDualScreen: roster.hasRightIPad, isFirstDualRun: false)
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSnapshot(reliable: true)
        } else {
            transport.send(.requestReplay(peerID: localPeerID), reliable: true)
        }
    }

    func setFallbackSteerInput(_ value: Double) {
        guard snapshot.needsSteerFallback else { return }
        if roster.isLocalHost {
            engine.updateSteerInput(value)
        } else {
            transport.send(.steerInput(peerID: localPeerID, value: value), reliable: false)
        }
    }

    func triggerFallbackWind() {
        guard snapshot.needsWindFallback else { return }
        if roster.isLocalHost {
            let fired = engine.triggerWind(from: RiverConstants.fallbackWindPeerID)
            snapshot = engine.snapshot
            handleLocalAudioAndHaptics(from: snapshot)
            if !fired {
                haptics.playWindWiggle()
            }
            broadcastSnapshot(reliable: true)
        } else {
            transport.send(.windShake(peerID: RiverConstants.fallbackWindPeerID), reliable: true)
        }
    }

    // MARK: - iPhone Controller Actions

    func selectControllerRole(_ role: ControllerRole) {
        guard formFactor == .iPhone else { return }
        localControllerRole = role
        configureMotionForRole(role)
        transport.send(.selectControllerRole(peerID: localPeerID, role: role), reliable: true)
    }

    func sendSteerInput(_ value: Double) {
        guard localControllerRole == .steer else { return }
        localSteerTilt = value
        transport.send(.steerInput(peerID: localPeerID, value: value), reliable: false)
    }

    func sendWindShake() {
        guard localControllerRole == .wind else { return }
        transport.send(.windShake(peerID: localPeerID), reliable: true)
    }

    // MARK: - Private Host Loop

    private func startHostLoopIfNeeded() {
        guard simTimer == nil else { return }
        lastFrameDate = .now
        simTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tickHost()
            }
        }
    }

    private func tickHost() {
        guard roster.isLocalHost else { return }
        let now = Date.now
        let dt = now.timeIntervalSince(lastFrameDate)
        lastFrameDate = now

        // In dual-iPad lobby before first "我在左边" choice, hold still until confirmed
        if isDualIPadLobbyVisible {
            return
        }

        let prevEventSeq = engine.snapshot.latestEvent?.sequence ?? 0
        engine.step(dt: dt)
        snapshot = engine.snapshot

        if !roster.hasRiverStarted && snapshot.elapsedTime > 0.2 {
            roster.hasRiverStarted = true
        }

        handleLocalAudioAndHaptics(from: snapshot)

        let eventChanged = (snapshot.latestEvent?.sequence ?? 0) != prevEventSeq
        if eventChanged || now.timeIntervalSince(lastBroadcastDate) >= (1.0 / 30.0) {
            broadcastSnapshot(reliable: eventChanged)
            lastBroadcastDate = now
        }
    }

    private func syncRosterIntoEngine() {
        engine.setDualScreen(roster.hasRightIPad)
        engine.setSteerPeer(roster.activeSteerPeerID)
        engine.setWindPeers(roster.activeWindPeerIDs)
    }

    private func broadcastSnapshot(reliable: Bool) {
        transport.send(.stateSnapshot(snapshot), reliable: reliable)
    }

    private func applyIPadAssignments(_ assignments: [String: IPadRole]) {
        for (peerID, role) in assignments where peerID != localPeerID {
            transport.send(.assignIPadRole(targetPeerID: peerID, role: role), to: [peerID], reliable: true)
        }
        if roster.isLocalHost {
            startHostLoopIfNeeded()
            if roster.hasRightIPad && !roster.hasRiverStarted {
                startDualRiverRun()
            } else {
                syncRosterIntoEngine()
                snapshot = engine.snapshot
                broadcastSnapshot(reliable: true)
            }
        }
    }

    private func configureMotionForRole(_ role: ControllerRole) {
        switch role {
        case .steer:
            motion.startSteer()
        case .wind:
            motion.startWind()
        case .unassigned:
            motion.stop()
        }
    }

    private func handleLocalAudioAndHaptics(from snap: GameSnapshot) {
        // React to wind wiggle/gust feedback on Wind iPhone
        if formFactor == .iPhone && localControllerRole == .wind, let gauge = snap.windStates[localPeerID] {
            if gauge.gustCount > lastObservedGustCount {
                lastObservedGustCount = gauge.gustCount
                localWindBurstTick += 1
                haptics.playWindGust()
            }
            if gauge.smallWiggleCount > lastObservedWiggleCount {
                lastObservedWiggleCount = gauge.smallWiggleCount
                localWindWiggleTick += 1
                haptics.playWindWiggle()
            }
        }

        guard let event = snap.latestEvent, event.sequence > lastHandledEventSequence else { return }
        lastHandledEventSequence = event.sequence

        // Audio plays on Host iPad so the room has one clean sound source (no echo between two iPads)
        if roster.isLocalHost {
            switch event.kind {
            case .gateGlowStarted:
                sound.playGateGlow()
            case .gatePassed:
                sound.playGatePassed()
            case .gustFired:
                sound.playGust(intensity: event.intensity)
            case .shoreArrived:
                sound.playShoreArrived(gatesPassed: snap.gatesPassed)
            }
        }

        // Haptics on the active Steer iPhone (per docs/game.md)
        if formFactor == .iPhone && localControllerRole == .steer {
            switch event.kind {
            case .gateGlowStarted:
                haptics.playGateGlow()
            case .gatePassed:
                haptics.playGatePassed()
            case .shoreArrived:
                haptics.playShoreArrived()
            case .gustFired:
                break
            }
        }
    }
}

// MARK: - MultipeerTransportDelegate

extension AppCoordinator: MultipeerTransportDelegate {
    func transport(_ transport: MultipeerTransport, didConnectPeer peerID: String) {
        connectedPeerCount = transport.connectedPeerIDs.count
        transport.send(
            .hello(peerID: localPeerID, formFactor: formFactor, displayName: displayName),
            to: [peerID],
            reliable: true
        )
        if formFactor == .iPhone && localControllerRole != .unassigned {
            transport.send(
                .selectControllerRole(peerID: localPeerID, role: localControllerRole),
                to: [peerID],
                reliable: true
            )
        }
    }

    func transport(_ transport: MultipeerTransport, didDisconnectPeer peerID: String) {
        connectedPeerCount = transport.connectedPeerIDs.count
        roster.removePeer(peerID)
        if roster.isLocalHost {
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSnapshot(reliable: true)
        }
    }

    func transport(_ transport: MultipeerTransport, didReceive message: WireMessage, from peerID: String) {
        switch message {
        case let .hello(remoteID, remoteForm, remoteName):
            let wasDual = roster.hasRightIPad
            let assigned = roster.registerPeer(peerID: remoteID, formFactor: remoteForm, displayName: remoteName)
            if roster.isLocalHost {
                if let iPadRole = assigned.iPadRole {
                    transport.send(.assignIPadRole(targetPeerID: remoteID, role: iPadRole), to: [remoteID], reliable: true)
                }
                if let controllerRole = assigned.controllerRole {
                    transport.send(.assignControllerRole(targetPeerID: remoteID, role: controllerRole), to: [remoteID], reliable: true)
                }
                syncRosterIntoEngine()
                // If second iPad joined while river already started, immediately update dual mode
                if !wasDual && roster.hasRightIPad && roster.hasRiverStarted {
                    engine.setDualScreen(true)
                }
                snapshot = engine.snapshot
                broadcastSnapshot(reliable: true)
            }

        case let .claimLeftIPad(claimantID, timestamp):
            let assignments = roster.claimLeftIPad(peerID: claimantID, timestamp: timestamp)
            applyIPadAssignments(assignments)

        case let .assignIPadRole(targetPeerID, role):
            roster.applyAssignedIPadRole(peerID: targetPeerID, role: role)
            if targetPeerID == localPeerID && role == .leftHost {
                startHostLoopIfNeeded()
            }

        case let .selectControllerRole(controllerPeerID, role):
            guard roster.isLocalHost else { return }
            let updates = roster.selectControllerRole(peerID: controllerPeerID, role: role)
            for (targetID, assignedRole) in updates {
                transport.send(.assignControllerRole(targetPeerID: targetID, role: assignedRole), to: [targetID], reliable: true)
            }
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSnapshot(reliable: true)

        case let .assignControllerRole(targetPeerID, role):
            if targetPeerID == localPeerID && formFactor == .iPhone {
                localControllerRole = role
                configureMotionForRole(role)
            }

        case let .steerInput(senderID, value):
            guard roster.isLocalHost else { return }
            // Accept from active steer peer OR from right iPad fallback when no steer phone connected
            if senderID == roster.activeSteerPeerID || snapshot.needsSteerFallback {
                engine.updateSteerInput(value)
            }

        case let .windShake(senderID):
            guard roster.isLocalHost else { return }
            engine.triggerWind(from: senderID)
            snapshot = engine.snapshot
            handleLocalAudioAndHaptics(from: snapshot)
            broadcastSnapshot(reliable: true)

        case .requestReplay:
            guard roster.isLocalHost else { return }
            requestReplay()

        case let .stateSnapshot(remoteSnapshot):
            guard !roster.isLocalHost else { return }
            snapshot = remoteSnapshot
            if remoteSnapshot.elapsedTime > 0.1 {
                roster.hasRiverStarted = true
            }
            handleLocalAudioAndHaptics(from: remoteSnapshot)
        }
    }
}
