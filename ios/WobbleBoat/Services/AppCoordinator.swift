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
    private(set) var localRockShakeTick: Int = 0
    private(set) var localHapticBanner: String = ""
    private(set) var isMuted: Bool = false
    var showConnectionLobby: Bool = false

    private let engine: RiverSimulationEngine
    private let transport: LocalNetworkTransport
    private let watchBridge: WatchBridge?
    private let motion = MotionController()
    private let haptics = HapticsManager()
    private let sound = SoundEngine()

    private var simTimer: Timer?
    private var lastFrameDate: Date = .now
    private var lastBroadcastDate: Date = .distantPast
    private var lastWatchPushDate: Date = .distantPast
    private var lastHandledEventSequence: Int = 0
    private var lastObservedWiggleCount: Int = 0
    private var lastObservedGustCount: Int = 0
    private var lastObservedTapCount: Int = 0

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
        self.engine = RiverSimulationEngine(levelIndex: 0, theme: .storybook, isDualScreen: false)
        self.snapshot = engine.snapshot
        self.transport = LocalNetworkTransport(localPeerID: localPeerID)
        self.watchBridge = isPad ? nil : WatchBridge(phonePeerID: localPeerID)

        self.transport.delegate = self
        self.watchBridge?.delegate = self

        self.motion.onSteerTilt = { [weak self] value in
            self?.sendSteerInput(value)
        }
        self.motion.onWindShake = { [weak self] in
            self?.sendWindShake()
        }

        transport.start()
        if isPad {
            startHostLoopIfNeeded()
            sound.startAmbientRiverIfNeeded()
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
            broadcastSnapshot()
        }
    }

    // MARK: - iPad Actions

    func toggleMute() {
        isMuted.toggle()
        sound.setMuted(isMuted)
    }

    func claimLeftIPad() {
        guard formFactor == .iPad else { return }
        let now = Date().timeIntervalSinceReferenceDate
        let assignments = roster.claimLeftIPad(peerID: localPeerID, timestamp: now)
        transport.send(.claimLeftIPad(peerID: localPeerID, timestamp: now))
        applyIPadAssignments(assignments)
    }

    func selectLevel(_ index: Int) {
        if roster.isLocalHost {
            roster.hasRiverStarted = true
            engine.startLevel(index, isDualScreen: roster.hasRightIPad)
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSnapshot()
        } else {
            transport.send(.selectLevel(index: index))
        }
    }

    func selectTheme(_ theme: RiverTheme) {
        if roster.isLocalHost {
            engine.setTheme(theme)
            snapshot = engine.snapshot
            broadcastSnapshot()
        } else {
            transport.send(.selectTheme(theme: theme))
        }
    }

    func requestReplay(nextLevel: Bool = false) {
        if roster.isLocalHost {
            roster.hasRiverStarted = true
            engine.startNewRun(nextLevel: nextLevel, isDualScreen: roster.hasRightIPad)
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSnapshot()
        } else {
            transport.send(.requestReplay(peerID: localPeerID, nextLevel: nextLevel))
        }
    }

    func setFallbackSteerInput(_ value: Double) {
        guard snapshot.needsSteerFallback else { return }
        if roster.isLocalHost {
            engine.updateSteerInput(value)
        } else {
            transport.send(.steerInput(peerID: localPeerID, value: value))
        }
    }

    func triggerFallbackWind() {
        guard snapshot.needsWindFallback else { return }
        if roster.isLocalHost {
            let fired = engine.triggerWind(from: RiverConstants.fallbackWindPeerID)
            snapshot = engine.snapshot
            handleLocalAudioAndHaptics(from: snapshot)
            if !fired { haptics.playWindWiggle() }
            broadcastSnapshot()
        } else {
            transport.send(.windShake(peerID: RiverConstants.fallbackWindPeerID))
        }
    }

    // MARK: - iPhone Controller Actions

    func selectControllerRole(_ role: ControllerRole) {
        guard formFactor == .iPhone else { return }
        localControllerRole = role
        configureMotionForRole(role)
        transport.send(.selectControllerRole(peerID: localPeerID, role: role))
    }

    func sendSteerInput(_ value: Double) {
        guard localControllerRole == .steer else { return }
        localSteerTilt = value
        transport.send(.steerInput(peerID: localPeerID, value: value))
    }

    func sendWindShake() {
        guard localControllerRole == .wind else { return }
        transport.send(.windShake(peerID: localPeerID))
    }

    func sendCopilotTap() {
        guard localControllerRole == .wind else { return }
        // Immediate Tier 1 light knock on tap for zero-latency feel
        haptics.playPaddleTap()
        localHapticBanner = "🦶 踩船攒力气！"
        transport.send(.copilotTap(peerID: localPeerID))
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

        if isDualIPadLobbyVisible || showConnectionLobby {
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
            broadcastSnapshot()
            lastBroadcastDate = now
        }
    }

    private func syncRosterIntoEngine() {
        engine.setDualScreen(roster.hasRightIPad)
        engine.setSteerPeer(roster.activeSteerPeerID, isWatch: roster.isWatchSteering)
        engine.setWindPeers(roster.activeWindPeerIDs)
    }

    private func broadcastSnapshot() {
        transport.send(.stateSnapshot(snapshot))
    }

    private func applyIPadAssignments(_ assignments: [String: IPadRole]) {
        for (peerID, role) in assignments where peerID != localPeerID {
            transport.send(.assignIPadRole(targetPeerID: peerID, role: role), to: [peerID])
        }
        if roster.isLocalHost {
            startHostLoopIfNeeded()
            if roster.hasRightIPad && !roster.hasRiverStarted {
                roster.hasRiverStarted = true
                engine.startLevel(snapshot.levelIndex, isDualScreen: true)
            }
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSnapshot()
        }
    }

    private func configureMotionForRole(_ role: ControllerRole) {
        switch role {
        case .steer: motion.startSteer()
        case .wind: motion.startWind()
        case .unassigned: motion.stop()
        }
    }

    private func handleLocalAudioAndHaptics(from snap: GameSnapshot) {
        // Co-Pilot per-device gust / wiggle / tap feedback
        if formFactor == .iPhone && localControllerRole == .wind, let gauge = snap.windStates[localPeerID] {
            if gauge.gustCount > lastObservedGustCount {
                lastObservedGustCount = gauge.gustCount
                localWindBurstTick += 1
                haptics.playWindGust(strong: snap.surgeEnergy > 0.9)
                localHapticBanner = "💨 推进震：大风冲刺！"
            }
            if gauge.smallWiggleCount > lastObservedWiggleCount {
                lastObservedWiggleCount = gauge.smallWiggleCount
                localWindWiggleTick += 1
                haptics.playWindWiggle()
            }
            if gauge.tapCount > lastObservedTapCount {
                lastObservedTapCount = gauge.tapCount
            }
        }

        // Forward state to paired Apple Watch at ~15Hz or immediately on event
        if let watchBridge {
            let now = Date.now
            let hasNewEvent = (snap.latestEvent?.sequence ?? 0) > lastHandledEventSequence
            if hasNewEvent || now.timeIntervalSince(lastWatchPushDate) >= (1.0 / 15.0) {
                watchBridge.sendStateToWatch(snapshot: snap)
                lastWatchPushDate = now
            }
        }

        guard let event = snap.latestEvent, event.sequence > lastHandledEventSequence else { return }
        lastHandledEventSequence = event.sequence

        // Rock hit shakes BOTH iPads and ALL connected phones!
        if event.kind == .rockHit {
            localRockShakeTick += 1
            localHapticBanner = "🪨 强震：撞到石头啦！"
            if formFactor == .iPhone {
                haptics.playRockHit()
            }
        }

        // Audio plays on Host iPad (single clean room audio source)
        if roster.isLocalHost {
            switch event.kind {
            case .gateGlowStarted: sound.playGateGlow()
            case .gatePassed: sound.playGatePassed()
            case .gustFired: sound.playGust(intensity: event.intensity)
            case .paddleTapped: sound.playPaddleTap(chargeRatio: event.intensity)
            case .rockHit: sound.playRockHit()
            case .shoreArrived: sound.playShoreArrived(gatesPassed: snap.gatesPassed)
            }
        }

        // Haptics on Steer & Co-Pilot iPhones
        if formFactor == .iPhone {
            switch event.kind {
            case .gateGlowStarted:
                haptics.playGateGlow()
                localHapticBanner = localControllerRole == .steer ? "✨ 轻震：门亮啦稳住！" : "✨ 轻震：门亮啦快摇！"
            case .gatePassed:
                if localControllerRole == .steer {
                    haptics.playGatePassed()
                    localHapticBanner = "💥 强震：穿过门啦！"
                }
            case .shoreArrived:
                haptics.playShoreArrived()
                localHapticBanner = "🎉 欢快连震：到岸撒花！"
            case .gustFired, .paddleTapped, .rockHit:
                break
            }
        }
    }
}

// MARK: - LocalNetworkTransportDelegate

extension AppCoordinator: LocalNetworkTransportDelegate {
    func transport(_ transport: LocalNetworkTransport, didConnectPeer peerID: String) {
        connectedPeerCount = transport.connectedPeerIDs.count
        transport.send(
            .hello(peerID: localPeerID, formFactor: formFactor, displayName: displayName),
            to: [peerID]
        )
        if formFactor == .iPhone && localControllerRole != .unassigned {
            transport.send(
                .selectControllerRole(peerID: localPeerID, role: localControllerRole),
                to: [peerID]
            )
        }
    }

    func transport(_ transport: LocalNetworkTransport, didDisconnectPeer peerID: String) {
        connectedPeerCount = transport.connectedPeerIDs.count
        roster.removePeer(peerID)
        if roster.isLocalHost {
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSnapshot()
        }
    }

    func transport(_ transport: LocalNetworkTransport, didReceive message: WireMessage, from peerID: String) {
        switch message {
        case let .hello(remoteID, remoteForm, remoteName):
            let wasDual = roster.hasRightIPad
            let assigned = roster.registerPeer(peerID: remoteID, formFactor: remoteForm, displayName: remoteName)
            if roster.isLocalHost {
                if let iPadRole = assigned.iPadRole {
                    transport.send(.assignIPadRole(targetPeerID: remoteID, role: iPadRole), to: [remoteID])
                }
                if let controllerRole = assigned.controllerRole {
                    transport.send(.assignControllerRole(targetPeerID: remoteID, role: controllerRole), to: [remoteID])
                }
                syncRosterIntoEngine()
                if !wasDual && roster.hasRightIPad && roster.hasRiverStarted {
                    engine.setDualScreen(true)
                }
                snapshot = engine.snapshot
                broadcastSnapshot()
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
                transport.send(.assignControllerRole(targetPeerID: targetID, role: assignedRole), to: [targetID])
            }
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSnapshot()

        case let .assignControllerRole(targetPeerID, role):
            if targetPeerID == localPeerID && formFactor == .iPhone {
                localControllerRole = role
                configureMotionForRole(role)
            }

        case let .watchJoined(watchPeerID, _):
            guard roster.isLocalHost else { return }
            let updates = roster.registerWatchSteer(watchPeerID: watchPeerID)
            for (targetID, assignedRole) in updates where targetID != watchPeerID {
                transport.send(.assignControllerRole(targetPeerID: targetID, role: assignedRole), to: [targetID])
            }
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSnapshot()

        case let .watchLeft(watchPeerID):
            guard roster.isLocalHost else { return }
            roster.removePeer(watchPeerID)
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSnapshot()

        case let .steerInput(senderID, value):
            guard roster.isLocalHost else { return }
            if senderID == roster.activeSteerPeerID || snapshot.needsSteerFallback {
                engine.updateSteerInput(value)
            }

        case let .windShake(senderID):
            guard roster.isLocalHost else { return }
            engine.triggerWind(from: senderID)
            snapshot = engine.snapshot
            handleLocalAudioAndHaptics(from: snapshot)
            broadcastSnapshot()

        case let .copilotTap(senderID):
            guard roster.isLocalHost else { return }
            engine.triggerCopilotTap(from: senderID)
            snapshot = engine.snapshot
            handleLocalAudioAndHaptics(from: snapshot)
            broadcastSnapshot()

        case let .selectLevel(index):
            guard roster.isLocalHost else { return }
            selectLevel(index)

        case let .selectTheme(theme):
            guard roster.isLocalHost else { return }
            selectTheme(theme)

        case let .requestReplay(_, nextLevel):
            guard roster.isLocalHost else { return }
            requestReplay(nextLevel: nextLevel)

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

// MARK: - WatchBridgeDelegate (on paired iPhone)

extension AppCoordinator: WatchBridgeDelegate {
    func watchBridgeDidConnectWatch(_ watchPeerID: String) {
        transport.send(.watchJoined(watchPeerID: watchPeerID, viaPhonePeerID: localPeerID))
    }

    func watchBridgeDidDisconnectWatch(_ watchPeerID: String) {
        transport.send(.watchLeft(watchPeerID: watchPeerID))
    }

    func watchBridgeDidReceiveSteer(_ value: Double, from watchPeerID: String) {
        transport.send(.steerInput(peerID: watchPeerID, value: value))
    }

    func watchBridgeDidRequestReplay(from watchPeerID: String) {
        transport.send(.requestReplay(peerID: watchPeerID, nextLevel: true))
    }
}
