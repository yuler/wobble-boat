import Foundation

/// Pure-Swift deterministic simulation engine running on the Left Host iPad.
public final class RiverSimulationEngine {
    public private(set) var snapshot: GameSnapshot
    private var eventSequence: Int = 0
    private var lastSurgeWindowTime: Double = -10
    private var gateWaitLockedID: Int?
    private var rockCooldowns: [Int: Double] = [:]

    public init(levelIndex: Int = 0, theme: RiverTheme = .storybook, isDualScreen: Bool = false) {
        let spec = LevelCatalog.level(at: levelIndex)
        self.snapshot = GameSnapshot(
            runID: 1,
            levelIndex: max(0, min(LevelCatalog.all.count - 1, levelIndex)),
            theme: theme,
            phase: .sailing,
            isPaused: false,
            isDualScreen: isDualScreen,
            shoreX: spec.shoreX,
            gates: spec.gates,
            rocks: spec.rocks,
            windStates: [RiverConstants.fallbackWindPeerID: WindGaugeState()]
        )
    }

    // MARK: - Run Lifecycle

    public func startLevel(_ levelIndex: Int, isDualScreen: Bool? = nil) {
        let clamped = max(0, min(LevelCatalog.all.count - 1, levelIndex))
        let spec = LevelCatalog.level(at: clamped)
        let dual = isDualScreen ?? snapshot.isDualScreen
        let nextRunID = snapshot.runID + 1
        let steerPeer = snapshot.steerPeerID
        let watchSteer = snapshot.isWatchSteering
        let windPeers = snapshot.windPeerIDs
        let currentTheme = snapshot.theme

        var resetWindStates: [String: WindGaugeState] = [
            RiverConstants.fallbackWindPeerID: WindGaugeState()
        ]
        for peer in windPeers {
            resetWindStates[peer] = WindGaugeState()
        }

        gateWaitLockedID = nil
        lastSurgeWindowTime = -10
        rockCooldowns.removeAll()

        snapshot = GameSnapshot(
            runID: nextRunID,
            levelIndex: clamped,
            theme: currentTheme,
            phase: .sailing,
            isPaused: false,
            isDualScreen: dual,
            elapsedTime: 0,
            shoreElapsedTime: 0,
            boatX: RiverConstants.boatStartX,
            boatY: 0.5,
            boatHeading: 0,
            boatSpeed: RiverConstants.baseDriftSpeed * spec.speedMultiplier,
            surgeEnergy: 0,
            isWaitingAtGate: false,
            cameraX: 0,
            cameraShake: 0,
            shoreX: spec.shoreX,
            gates: spec.gates,
            rocks: spec.rocks,
            gatesPassed: 0,
            rockHits: 0,
            wake: [],
            steerInput: snapshot.steerInput,
            lastGustTime: -10,
            activeGustStack: 0,
            windStates: resetWindStates,
            steerPeerID: steerPeer,
            isWatchSteering: watchSteer,
            windPeerIDs: windPeers,
            latestEvent: nil
        )
    }

    public func startNewRun(nextLevel: Bool = false, isDualScreen: Bool? = nil) {
        let targetIndex = nextLevel ? ((snapshot.levelIndex + 1) % LevelCatalog.all.count) : snapshot.levelIndex
        startLevel(targetIndex, isDualScreen: isDualScreen)
    }

    public func setTheme(_ theme: RiverTheme) {
        snapshot.theme = theme
    }

    public func setDualScreen(_ isDual: Bool) {
        snapshot.isDualScreen = isDual
    }

    public func setPaused(_ paused: Bool) {
        snapshot.isPaused = paused
    }

    // MARK: - Roster & Controls

    public func setSteerPeer(_ peerID: String?, isWatch: Bool = false) {
        snapshot.steerPeerID = peerID
        snapshot.isWatchSteering = isWatch
    }

    public func setWindPeers(_ peerIDs: [String]) {
        snapshot.windPeerIDs = peerIDs
        for peer in peerIDs where snapshot.windStates[peer] == nil {
            snapshot.windStates[peer] = WindGaugeState()
        }
        snapshot.windStates = snapshot.windStates.filter { key, _ in
            key == RiverConstants.fallbackWindPeerID || peerIDs.contains(key)
        }
    }

    public func updateSteerInput(_ rawValue: Double) {
        snapshot.steerInput = max(-1.0, min(1.0, rawValue))
    }

    /// Co-pilot tapped the pedal/power button: adds +34% charge + gentle nudge; bursts at 100%!
    @discardableResult
    public func triggerCopilotTap(from peerID: String) -> Bool {
        if snapshot.phase == .arrived {
            startNewRun(nextLevel: true)
            return true
        }
        guard !snapshot.isPaused else { return false }

        var state = snapshot.windStates[peerID] ?? WindGaugeState()
        state.tapPower = min(1.0, state.tapPower + 0.34)
        state.tapCount += 1

        // Gentle immediate paddle nudge
        snapshot.surgeEnergy = min(1.8, snapshot.surgeEnergy + 0.14)
        snapshot.lastGustTime = snapshot.elapsedTime

        if state.tapPower >= 0.999 {
            state.tapPower = 0.0
            state.gustCount += 1
            snapshot.windStates[peerID] = state
            applyWindBurst(fromTapCharge: true)
            return true
        } else {
            snapshot.windStates[peerID] = state
            emit(.paddleTapped, intensity: state.tapPower)
            return false
        }
    }

    /// Co-pilot shook phone (or iPad fallback wind was tapped).
    @discardableResult
    public func triggerWind(from peerID: String) -> Bool {
        if snapshot.phase == .arrived {
            startNewRun(nextLevel: true)
            return true
        }
        guard !snapshot.isPaused else { return false }

        var state = snapshot.windStates[peerID] ?? WindGaugeState()
        guard state.isReady else {
            state.smallWiggleCount += 1
            snapshot.windStates[peerID] = state
            return false
        }

        state.charge = 0.0
        state.gustCount += 1
        snapshot.windStates[peerID] = state
        applyWindBurst(fromTapCharge: false)
        return true
    }

    // MARK: - Simulation Step

    public func step(dt rawDT: Double) {
        guard !snapshot.isPaused else { return }
        let dt = max(0.0, min(rawDT, 0.1))
        guard dt > 0 else { return }

        snapshot.elapsedTime += dt
        snapshot.cameraShake = max(0, snapshot.cameraShake - dt * 3.5)

        // Refill each wind controller independently (~1s) & gently decay idle tapPower
        for key in snapshot.windStates.keys {
            if var state = snapshot.windStates[key] {
                if state.charge < 1.0 {
                    state.charge = min(1.0, state.charge + dt / RiverConstants.windCooldownSeconds)
                }
                if state.tapPower > 0 && snapshot.elapsedTime - snapshot.lastGustTime > 2.4 {
                    state.tapPower = max(0, state.tapPower - dt * 0.08)
                }
                snapshot.windStates[key] = state
            }
        }

        if snapshot.phase == .arrived {
            snapshot.shoreElapsedTime += dt
            snapshot.surgeEnergy = max(0, snapshot.surgeEnergy - dt * 1.5)
            snapshot.boatSpeed = 0
            return
        }

        // Smooth heading
        let targetHeading = snapshot.steerInput * RiverConstants.maxHeadingRadians
        let headingLerp = min(1.0, dt * 10.0)
        snapshot.boatHeading += (targetHeading - snapshot.boatHeading) * headingLerp

        updateGateStatesBeforeMove()

        let spec = snapshot.currentLevel
        let baseSpeed = RiverConstants.baseDriftSpeed * spec.speedMultiplier
        let forwardSpeed: Double
        if snapshot.isWaitingAtGate && snapshot.surgeEnergy < 0.15 {
            forwardSpeed = 0.0
        } else {
            forwardSpeed = baseSpeed + snapshot.surgeEnergy * 0.85
        }
        snapshot.boatSpeed = forwardSpeed

        snapshot.boatX += forwardSpeed * dt
        let lateralSpeed = sin(snapshot.boatHeading) * RiverConstants.lateralSpeedFactor
        let lateralMultiplier = snapshot.isWaitingAtGate ? 0.55 : 1.0
        snapshot.boatY += lateralSpeed * lateralMultiplier * dt
        snapshot.boatY = max(RiverConstants.minRiverY, min(RiverConstants.maxRiverY, snapshot.boatY))

        checkRockCollisions()

        if snapshot.surgeEnergy > 0 {
            let decayRate = snapshot.surgeEnergy > 0.8 ? 0.78 : 1.05
            snapshot.surgeEnergy = max(0, snapshot.surgeEnergy - decayRate * dt)
        }
        if snapshot.surgeEnergy < 0.05 {
            snapshot.activeGustStack = 0
        }

        updateGateStatesAfterMove()
        updateWake()
        updateCamera(dt: dt)

        if snapshot.boatX >= snapshot.shoreX {
            snapshot.boatX = snapshot.shoreX
            snapshot.phase = .arrived
            snapshot.shoreElapsedTime = 0
            snapshot.isWaitingAtGate = false
            emit(.shoreArrived, intensity: Double(snapshot.gatesPassed) / 3.0)
        }
    }

    // MARK: - Private Helpers

    private func applyWindBurst(fromTapCharge: Bool) {
        if snapshot.elapsedTime - lastSurgeWindowTime <= 0.70 {
            snapshot.activeGustStack = min(4, snapshot.activeGustStack + 1)
        } else {
            snapshot.activeGustStack = 1
        }
        lastSurgeWindowTime = snapshot.elapsedTime
        snapshot.lastGustTime = snapshot.elapsedTime

        let alignedGlowingGateIndex = snapshot.gates.firstIndex { gate in
            gate.status == .glowing &&
            gate.x >= snapshot.boatX - 0.06 &&
            gate.contains(y: snapshot.boatY)
        }

        if let idx = alignedGlowingGateIndex {
            let stackBonus = Double(snapshot.activeGustStack - 1) * 0.28
            snapshot.surgeEnergy = min(2.5, max(snapshot.surgeEnergy, 0) + 1.15 + stackBonus)
            snapshot.isWaitingAtGate = false
            gateWaitLockedID = nil
            if snapshot.gates[idx].x - snapshot.boatX <= 0.45 {
                markGatePassed(at: idx)
            }
            emit(.gustFired, intensity: 1.1 + stackBonus)
        } else {
            let stackBonus = Double(snapshot.activeGustStack - 1) * 0.14
            let push = fromTapCharge ? 0.55 : 0.40
            snapshot.surgeEnergy = min(1.4, max(snapshot.surgeEnergy, 0) + push + stackBonus)
            emit(.gustFired, intensity: 0.55 + stackBonus)
        }
    }

    private func checkRockCollisions() {
        for rock in snapshot.rocks {
            if let until = rockCooldowns[rock.id], snapshot.elapsedTime < until {
                continue
            }
            let dx = (snapshot.boatX - rock.x) * 1.15
            let dy = snapshot.boatY - rock.y
            let hitDist = rock.radius + 0.068
            if hypot(dx, dy) < hitDist {
                rockCooldowns[rock.id] = snapshot.elapsedTime + 1.0
                snapshot.rockHits += 1
                snapshot.cameraShake = 1.0
                snapshot.surgeEnergy *= 0.35

                let pushDir: Double = dy >= 0 ? 1.0 : -1.0
                snapshot.boatY = max(RiverConstants.minRiverY, min(RiverConstants.maxRiverY, snapshot.boatY + pushDir * 0.08))
                emit(.rockHit, intensity: 1.0)
            }
        }
    }

    private func updateGateStatesBeforeMove() {
        var waiting = false

        for i in snapshot.gates.indices {
            let gate = snapshot.gates[i]
            guard gate.status == .upcoming || gate.status == .glowing else { continue }

            let dist = gate.x - snapshot.boatX
            if gate.status == .upcoming && dist <= RiverConstants.gateGlowDistance && dist > -0.05 {
                snapshot.gates[i].status = .glowing
                emit(.gateGlowStarted, intensity: 1.0)
            }

            if snapshot.gates[i].status == .glowing {
                if dist <= RiverConstants.gateWaitDistance && dist > 0.02 && gate.contains(y: snapshot.boatY) {
                    if snapshot.surgeEnergy < 0.18 {
                        waiting = true
                        gateWaitLockedID = gate.id
                    }
                } else if gateWaitLockedID == gate.id && !gate.contains(y: snapshot.boatY) {
                    gateWaitLockedID = nil
                }
            }
        }

        snapshot.isWaitingAtGate = waiting
    }

    private func updateGateStatesAfterMove() {
        for i in snapshot.gates.indices {
            let gate = snapshot.gates[i]
            guard gate.status == .glowing else { continue }

            if snapshot.boatX >= gate.x {
                if gate.contains(y: snapshot.boatY) && snapshot.surgeEnergy > 0.20 {
                    markGatePassed(at: i)
                } else if snapshot.boatX >= gate.x + 0.12 {
                    snapshot.gates[i].status = .missed
                    if gateWaitLockedID == gate.id {
                        gateWaitLockedID = nil
                    }
                }
            }
        }
    }

    private func markGatePassed(at index: Int) {
        guard snapshot.gates[index].status != .passed else { return }
        snapshot.gates[index].status = .passed
        snapshot.gatesPassed = snapshot.gates.filter { $0.status == .passed }.count
        emit(.gatePassed, intensity: 1.0)
    }

    private func updateWake() {
        let intensity = min(1.0, snapshot.surgeEnergy)
        if intensity > 0.08 || snapshot.wake.isEmpty {
            let shouldAppend: Bool
            if let last = snapshot.wake.last {
                shouldAppend = abs(snapshot.boatX - last.x) >= 0.035 || abs(snapshot.boatY - last.y) >= 0.02
            } else {
                shouldAppend = true
            }
            if shouldAppend {
                snapshot.wake.append(WakePoint(x: snapshot.boatX, y: snapshot.boatY, intensity: intensity))
                if snapshot.wake.count > 42 {
                    snapshot.wake.removeFirst(snapshot.wake.count - 42)
                }
            }
        }
    }

    private func updateCamera(dt: Double) {
        let maxCameraX = max(0, snapshot.shoreX - 1.55)
        let desiredCameraX = max(0, min(maxCameraX, snapshot.boatX - RiverConstants.boatHomeScreenX))

        let followRate: Double
        if snapshot.surgeEnergy > 0.45 {
            followRate = 0.52
        } else {
            let currentScreenX = snapshot.boatX - snapshot.cameraX
            if currentScreenX > 0.85 && currentScreenX < 1.18 {
                followRate = 2.8
            } else {
                followRate = 1.65
            }
        }

        let alpha = min(1.0, dt * followRate)
        snapshot.cameraX += (desiredCameraX - snapshot.cameraX) * alpha

        let minCameraForVisibility = snapshot.boatX - 1.68
        if snapshot.cameraX < minCameraForVisibility {
            snapshot.cameraX = minCameraForVisibility
        }
        snapshot.cameraX = max(0, min(maxCameraX, snapshot.cameraX))
    }

    private func emit(_ kind: GameEventKind, intensity: Double) {
        eventSequence += 1
        snapshot.latestEvent = GameEvent(sequence: eventSequence, kind: kind, intensity: intensity)
    }
}
