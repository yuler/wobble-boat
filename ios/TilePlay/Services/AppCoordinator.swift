import Foundation
import Observation
import SwiftUI
import TilePlayCore
import UIKit

@MainActor
@Observable
final class AppCoordinator {
    let formFactor: DeviceFormFactor
    let localPeerID: String
    let displayName: String

    private(set) var roster: SessionRoster
    private(set) var snapshot: GameSnapshot
    private(set) var connectedPeerCount: Int = 0
    private(set) var localControllerRoleID: String?
    private(set) var localGravityX: Double = 0
    private(set) var localGravityY: Double = 0
    private(set) var localWindWiggleTick: Int = 0
    private(set) var localWindBurstTick: Int = 0
    private(set) var localRockShakeTick: Int = 0
    private(set) var localHapticBanner: String = ""
    private(set) var isMuted: Bool = false
    var showConnectionLobby: Bool = false
    var forceShowIPadControls: Bool = false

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

        self.motion.onGravityChange = { [weak self] gx, gy in
            self?.sendGravityInput(x: gx, y: gy)
        }
        self.motion.onShakeImpulse = { [weak self] in
            self?.sendControllerAction(.shake)
        }

        transport.start()
        if isPad {
            startHostLoopIfNeeded()
        }
    }

    // MARK: - Derived UI State

    var screenSlot: ScreenSlot {
        roster.localScreenSlot
    }

    var isDualScreen: Bool {
        roster.isDualScreen
    }

    var activeGame: GameID? {
        roster.activeGame
    }

    var activeGameDescriptor: GameDescriptor {
        roster.activeGameDescriptor
    }

    var localRoleSpec: ControllerRoleSpec? {
        guard let roleID = localControllerRoleID else { return nil }
        return activeGameDescriptor.role(id: roleID)
    }

    var localWindGauge: WindGaugeState {
        snapshot.windStates[localPeerID] ?? WindGaugeState()
    }

    var fallbackWindGauge: WindGaugeState {
        snapshot.windStates[RiverConstants.fallbackWindPeerID] ?? WindGaugeState()
    }

    var showIPadSteerControls: Bool {
        forceShowIPadControls || snapshot.needsSteerFallback
    }

    var showIPadWindControls: Bool {
        forceShowIPadControls || snapshot.needsWindFallback
    }

    // MARK: - Scene Phase (Lock Screen / Background)

    func handleScenePhaseChange(_ newPhase: ScenePhase) {
        if roster.isLocalHost && roster.activeGame != nil {
            let shouldPause = (newPhase != .active)
            engine.setPaused(shouldPause)
            snapshot = engine.snapshot
            broadcastSessionSnapshot()
        }
    }

    // MARK: - Platform / Hub Actions

    func toggleMute() {
        isMuted.toggle()
        sound.setMuted(isMuted)
    }

    func swapScreens() {
        guard formFactor == .iPad, roster.isDualScreen else { return }
        if roster.isLocalHost {
            if roster.swapScreens() {
                broadcastSessionSnapshot()
            }
        } else {
            transport.send(.swapScreens)
        }
    }

    func openGame(_ gameID: GameID) {
        if roster.isLocalHost {
            roster.activeGame = gameID
            switch gameID {
            case .wobbleBoat:
                engine.startLevel(snapshot.levelIndex, isDualScreen: roster.isDualScreen)
                syncRosterIntoEngine()
                snapshot = engine.snapshot
                sound.startAmbientRiverIfNeeded()
            }
            broadcastSessionSnapshot()
        } else {
            transport.send(.selectGame(gameID: gameID))
        }
    }

    func returnToHub() {
        if roster.isLocalHost {
            roster.activeGame = nil
            engine.setPaused(false)
            snapshot = engine.snapshot
            broadcastSessionSnapshot()
        } else {
            transport.send(.selectGame(gameID: nil))
        }
    }

    // MARK: - Wobble Boat iPad Actions (1st-class iPad input + host commands)

    func selectLevel(_ index: Int) {
        if roster.isLocalHost {
            engine.startLevel(index, isDualScreen: roster.isDualScreen)
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSessionSnapshot()
        } else {
            transport.send(.wobbleBoatCommand(.selectLevel(index: index)))
        }
    }

    func selectTheme(_ theme: RiverTheme) {
        if roster.isLocalHost {
            engine.setTheme(theme)
            snapshot = engine.snapshot
            broadcastSessionSnapshot()
        } else {
            transport.send(.wobbleBoatCommand(.selectTheme(theme: theme)))
        }
    }

    func requestReplay(nextLevel: Bool = false) {
        if roster.isLocalHost {
            engine.startNewRun(nextLevel: nextLevel, isDualScreen: roster.isDualScreen)
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSessionSnapshot()
        } else {
            transport.send(.wobbleBoatCommand(.requestReplay(peerID: localPeerID, nextLevel: nextLevel)))
        }
    }

    func setIPadSteerInput(_ value: Double) {
        if roster.isLocalHost {
            engine.updateSteerInput(value)
        } else {
            transport.send(.controllerInput(peerID: localPeerID, input: ControllerInput(gravityX: value)))
        }
    }

    func triggerIPadWind() {
        if roster.isLocalHost {
            let fired = engine.triggerWind(from: RiverConstants.fallbackWindPeerID)
            snapshot = engine.snapshot
            handleLocalAudioAndHaptics(from: snapshot)
            if !fired { haptics.playWindWiggle() }
            broadcastSessionSnapshot()
        } else {
            transport.send(.controllerInput(peerID: localPeerID, input: ControllerInput(action: .shake)))
        }
    }

    // MARK: - iPhone Controller Actions

    func selectControllerRole(_ roleID: String?) {
        guard formFactor == .iPhone else { return }
        localControllerRoleID = roleID
        configureMotionForCurrentRole()
        transport.send(.selectControllerRole(peerID: localPeerID, roleID: roleID))
    }

    func recalibrateMotionZero() {
        motion.recalibrateZero()
        haptics.playPaddleTap()
        localHapticBanner = "🧭 已校准水平零点"
    }

    func sendGravityInput(x: Double, y: Double = 0) {
        guard localControllerRoleID != nil else { return }
        localGravityX = x
        localGravityY = y
        transport.send(.controllerInput(peerID: localPeerID, input: ControllerInput(gravityX: x, gravityY: y)))
    }

    func sendControllerAction(_ action: ControllerAction) {
        guard localControllerRoleID != nil else { return }
        if action == .primaryTap {
            haptics.playPaddleTap()
            localHapticBanner = "🦶 踩船攒力气！"
        }
        transport.send(.controllerInput(peerID: localPeerID, input: ControllerInput(action: action)))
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

        guard roster.activeGame == .wobbleBoat, !showConnectionLobby else {
            return
        }

        let prevEventSeq = engine.snapshot.latestEvent?.sequence ?? 0
        engine.step(dt: dt)
        snapshot = engine.snapshot

        handleLocalAudioAndHaptics(from: snapshot)

        let eventChanged = (snapshot.latestEvent?.sequence ?? 0) != prevEventSeq
        if eventChanged || now.timeIntervalSince(lastBroadcastDate) >= (1.0 / 30.0) {
            broadcastSessionSnapshot()
            lastBroadcastDate = now
        }
    }

    private func syncRosterIntoEngine() {
        engine.setDualScreen(roster.isDualScreen)
        let steerPeer = roster.activePeerID(forRole: GameCatalog.wobbleBoatSteerRoleID)
        let windPeers = roster.peerIDs(forRole: GameCatalog.wobbleBoatWindRoleID)
        engine.setSteerPeer(steerPeer, isWatch: roster.isWatchHoldingPrimaryRole)
        engine.setWindPeers(windPeers)
    }

    private func makeSessionSnapshot() -> SessionStateSnapshot {
        SessionStateSnapshot(
            hostPeerID: roster.hostPeerID ?? localPeerID,
            leftPeerID: roster.leftPeerID,
            rightPeerID: roster.rightPeerID,
            activeGame: roster.activeGame,
            peers: roster.peerSummaries,
            wobbleBoat: snapshot
        )
    }

    private func broadcastSessionSnapshot() {
        guard roster.isLocalHost else { return }
        transport.send(.sessionSnapshot(makeSessionSnapshot()))
    }

    private func configureMotionForCurrentRole() {
        guard formFactor == .iPhone else { return }
        if let spec = localRoleSpec {
            motion.configure(capabilities: spec.capabilities)
        } else {
            motion.stop()
        }
    }

    private func applyControllerInput(from senderID: String, input: ControllerInput) {
        guard roster.isLocalHost, roster.activeGame == .wobbleBoat else { return }
        let senderForm = roster.peers[senderID]?.formFactor
        let senderRole = roster.peers[senderID]?.controllerRoleID

        if let action = input.action {
            switch action {
            case .shake:
                let peerKey = (senderForm == .iPad) ? RiverConstants.fallbackWindPeerID : senderID
                engine.triggerWind(from: peerKey)
                snapshot = engine.snapshot
                handleLocalAudioAndHaptics(from: snapshot)
                broadcastSessionSnapshot()
            case .primaryTap:
                let peerKey = (senderForm == .iPad) ? RiverConstants.fallbackWindPeerID : senderID
                engine.triggerCopilotTap(from: peerKey)
                snapshot = engine.snapshot
                handleLocalAudioAndHaptics(from: snapshot)
                broadcastSessionSnapshot()
            case .secondaryTap:
                break
            case .replay:
                requestReplay(nextLevel: true)
            }
            return
        }

        // Continuous gravity tilt: accepted from active steer controller OR any iPad direct touch input.
        if senderForm == .iPad
            || senderRole == GameCatalog.wobbleBoatSteerRoleID
            || snapshot.needsSteerFallback {
            engine.updateSteerInput(input.gravityX)
        }
    }

    private func handleLocalAudioAndHaptics(from snap: GameSnapshot) {
        if formFactor == .iPhone && localControllerRoleID == GameCatalog.wobbleBoatWindRoleID,
           let gauge = snap.windStates[localPeerID] {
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

        if let watchBridge {
            let now = Date.now
            let hasNewEvent = (snap.latestEvent?.sequence ?? 0) > lastHandledEventSequence
            if hasNewEvent || now.timeIntervalSince(lastWatchPushDate) >= (1.0 / 15.0) {
                watchBridge.sendStateToWatch(activeGame: roster.activeGame, snapshot: snap)
                lastWatchPushDate = now
            }
        }

        guard let event = snap.latestEvent, event.sequence > lastHandledEventSequence else { return }
        lastHandledEventSequence = event.sequence

        if event.kind == .rockHit {
            localRockShakeTick += 1
            localHapticBanner = "🪨 强震：撞到石头啦！"
            if formFactor == .iPhone {
                haptics.playRockHit()
            }
        }

        if roster.isLocalHost && roster.activeGame == .wobbleBoat {
            switch event.kind {
            case .gateGlowStarted: sound.playGateGlow()
            case .gatePassed: sound.playGatePassed()
            case .gustFired: sound.playGust(intensity: event.intensity)
            case .paddleTapped: sound.playPaddleTap(chargeRatio: event.intensity)
            case .rockHit: sound.playRockHit()
            case .shoreArrived: sound.playShoreArrived(gatesPassed: snap.gatesPassed)
            }
        }

        if formFactor == .iPhone {
            switch event.kind {
            case .gateGlowStarted:
                haptics.playGateGlow()
                localHapticBanner = (localControllerRoleID == GameCatalog.wobbleBoatSteerRoleID)
                    ? "✨ 轻震：门亮啦稳住！"
                    : "✨ 轻震：门亮啦快摇！"
            case .gatePassed:
                if localControllerRoleID == GameCatalog.wobbleBoatSteerRoleID {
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
            .hello(
                peerID: localPeerID,
                formFactor: formFactor,
                displayName: displayName,
                hasActiveGame: roster.activeGame != nil
            ),
            to: [peerID]
        )
        if formFactor == .iPhone, let roleID = localControllerRoleID {
            transport.send(.selectControllerRole(peerID: localPeerID, roleID: roleID), to: [peerID])
        }
    }

    func transport(_ transport: LocalNetworkTransport, didDisconnectPeer peerID: String) {
        connectedPeerCount = transport.connectedPeerIDs.count
        roster.removePeer(peerID)
        if roster.isLocalHost {
            startHostLoopIfNeeded()
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSessionSnapshot()
        }
    }

    func transport(_ transport: LocalNetworkTransport, didReceive message: WireMessage, from peerID: String) {
        switch message {
        case let .hello(remoteID, remoteForm, remoteName, remoteHasActiveGame):
            roster.registerPeer(
                peerID: remoteID,
                formFactor: remoteForm,
                displayName: remoteName,
                remoteHasActiveGame: remoteHasActiveGame
            )
            if roster.isLocalHost {
                startHostLoopIfNeeded()
                syncRosterIntoEngine()
                snapshot = engine.snapshot
                broadcastSessionSnapshot()
            }

        case .swapScreens:
            guard roster.isLocalHost else { return }
            if roster.swapScreens() {
                broadcastSessionSnapshot()
            }

        case let .selectGame(gameID):
            guard roster.isLocalHost else { return }
            if let gameID {
                openGame(gameID)
            } else {
                returnToHub()
            }

        case let .selectControllerRole(controllerPeerID, roleID):
            guard roster.isLocalHost else { return }
            _ = roster.selectControllerRole(peerID: controllerPeerID, roleID: roleID)
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSessionSnapshot()

        case let .watchJoined(watchPeerID, _):
            guard roster.isLocalHost else { return }
            _ = roster.registerWatch(watchPeerID: watchPeerID)
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSessionSnapshot()

        case let .watchLeft(watchPeerID):
            guard roster.isLocalHost else { return }
            roster.removePeer(watchPeerID)
            syncRosterIntoEngine()
            snapshot = engine.snapshot
            broadcastSessionSnapshot()

        case let .controllerInput(senderID, input):
            applyControllerInput(from: senderID, input: input)

        case let .wobbleBoatCommand(command):
            guard roster.isLocalHost else { return }
            switch command {
            case let .selectLevel(index):
                selectLevel(index)
            case let .selectTheme(theme):
                selectTheme(theme)
            case let .requestReplay(_, nextLevel):
                requestReplay(nextLevel: nextLevel)
            }

        case let .sessionSnapshot(remoteSession):
            guard remoteSession.hostPeerID != localPeerID else { return }
            roster.applyAuthoritativeSnapshot(remoteSession)
            if let wb = remoteSession.wobbleBoat {
                snapshot = wb
                handleLocalAudioAndHaptics(from: wb)
            }
            if formFactor == .iPhone {
                let assignedRole = roster.peers[localPeerID]?.controllerRoleID
                if assignedRole != localControllerRoleID {
                    localControllerRoleID = assignedRole
                    configureMotionForCurrentRole()
                }
            }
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

    func watchBridgeDidReceiveInput(_ input: ControllerInput, from watchPeerID: String) {
        transport.send(.controllerInput(peerID: watchPeerID, input: input))
    }
}
