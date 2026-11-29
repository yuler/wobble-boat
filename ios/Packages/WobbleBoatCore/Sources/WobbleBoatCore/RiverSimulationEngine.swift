import Foundation

/// Pure-Swift deterministic simulation engine running on the Host iPad.
public final class RiverSimulationEngine {
    public private(set) var snapshot: GameSnapshot
    private var eventSequence: Int = 0
    private var lastSurgeWindowTime: Double = -10
    private var gateWaitLockedID: Int?
    private var rngState: UInt64

    public init(seed: UInt64 = 0x574F_4242_4C45, isDualScreen: Bool = false, isFirstDualRun: Bool = false) {
        self.rngState = seed == 0 ? 1 : seed
        self.snapshot = GameSnapshot(
            runID: 1,
            phase: .sailing,
            isPaused: false,
            isDualScreen: isDualScreen,
            windStates: [RiverConstants.fallbackWindPeerID: WindGaugeState()]
        )
        self.snapshot.gates = Self.generateGates(rng: &self.rngState, isFirstDualRun: isFirstDualRun)
    }

    // MARK: - Run Lifecycle

    public func startNewRun(isDualScreen: Bool? = nil, isFirstDualRun: Bool = false) {
        let dual = isDualScreen ?? snapshot.isDualScreen
        let nextRunID = snapshot.runID + 1
        let steerPeer = snapshot.steerPeerID
        let windPeers = snapshot.windPeerIDs

        var resetWindStates: [String: WindGaugeState] = [
            RiverConstants.fallbackWindPeerID: WindGaugeState()
        ]
        for peer in windPeers {
            resetWindStates[peer] = WindGaugeState()
        }

        gateWaitLockedID = nil
        lastSurgeWindowTime = -10

        snapshot = GameSnapshot(
            runID: nextRunID,
            phase: .sailing,
            isPaused: false,
            isDualScreen: dual,
            elapsedTime: 0,
            shoreElapsedTime: 0,
            boatX: RiverConstants.boatStartX,
            boatY: 0.5,
            boatHeading: 0,
            boatSpeed: RiverConstants.baseDriftSpeed,
            surgeEnergy: 0,
            isWaitingAtGate: false,
            cameraX: 0,
            shoreX: RiverConstants.shoreX,
            gates: Self.generateGates(rng: &rngState, isFirstDualRun: isFirstDualRun),
            gatesPassed: 0,
            wake: [],
            steerInput: snapshot.steerInput,
            lastGustTime: -10,
            activeGustStack: 0,
            windStates: resetWindStates,
            steerPeerID: steerPeer,
            windPeerIDs: windPeers,
            latestEvent: nil
        )
    }

    public func setDualScreen(_ isDual: Bool) {
        snapshot.isDualScreen = isDual
    }

    public func setPaused(_ paused: Bool) {
        snapshot.isPaused = paused
    }

    // MARK: - Roster & Controls

    public func setSteerPeer(_ peerID: String?) {
        snapshot.steerPeerID = peerID
    }

    public func setWindPeers(_ peerIDs: [String]) {
        snapshot.windPeerIDs = peerIDs
        for peer in peerIDs where snapshot.windStates[peer] == nil {
            snapshot.windStates[peer] = WindGaugeState()
        }
        // Keep fallback state plus active wind peers
        snapshot.windStates = snapshot.windStates.filter { key, _ in
            key == RiverConstants.fallbackWindPeerID || peerIDs.contains(key)
        }
    }

    public func updateSteerInput(_ rawValue: Double) {
        let clamped = max(-1.0, min(1.0, rawValue))
        snapshot.steerInput = clamped
    }

    /// Processes a shake from a wind controller (or iPad fallback).
    /// Returns true if a gust fired (or replay triggered), false if still on cooldown.
    @discardableResult
    public func triggerWind(from peerID: String) -> Bool {
        if snapshot.phase == .arrived {
            // Shaking a wind phone on the shore starts a new run!
            startNewRun()
            return true
        }
        guard !snapshot.isPaused else { return false }

        var state = snapshot.windStates[peerID] ?? WindGaugeState()
        guard state.isReady else {
            state.smallWiggleCount += 1
            snapshot.windStates[peerID] = state
            return false
        }

        // Consume wind charge for this peer
        state.charge = 0.0
        state.gustCount += 1
        snapshot.windStates[peerID] = state

        // Track stacking if another wind peer fired recently (within 0.65s)
        if snapshot.elapsedTime - lastSurgeWindowTime <= 0.65 {
            snapshot.activeGustStack = min(4, snapshot.activeGustStack + 1)
        } else {
            snapshot.activeGustStack = 1
        }
        lastSurgeWindowTime = snapshot.elapsedTime
        snapshot.lastGustTime = snapshot.elapsedTime

        // Check if aligned with a glowing gate
        let alignedGlowingGateIndex = snapshot.gates.firstIndex { gate in
            gate.status == .glowing &&
            gate.x >= snapshot.boatX - 0.05 &&
            gate.contains(y: snapshot.boatY)
        }

        if let idx = alignedGlowingGateIndex {
            // Big gust through the glowing gate!
            let stackBonus = Double(snapshot.activeGustStack - 1) * 0.28
            snapshot.surgeEnergy = min(2.4, max(snapshot.surgeEnergy, 0) + 1.25 + stackBonus)
            snapshot.isWaitingAtGate = false
            gateWaitLockedID = nil
            // Mark gate as passing/passed if very close, otherwise step() will mark it as boat crosses x
            if snapshot.gates[idx].x - snapshot.boatX <= 0.35 {
                markGatePassed(at: idx)
            }
            emit(.gustFired, intensity: 1.0 + stackBonus)
        } else {
            // Not aligned with a glowing gate: short mild push
            let stackBonus = Double(snapshot.activeGustStack - 1) * 0.14
            snapshot.surgeEnergy = min(1.2, max(snapshot.surgeEnergy, 0) + 0.38 + stackBonus)
            emit(.gustFired, intensity: 0.45 + stackBonus)
        }

        return true
    }

    // MARK: - Simulation Step

    public func step(dt rawDT: Double) {
        guard !snapshot.isPaused else { return }
        let dt = max(0.0, min(rawDT, 0.1))
        guard dt > 0 else { return }

        snapshot.elapsedTime += dt

        // Refill every wind controller independently (~1 second to full)
        for key in snapshot.windStates.keys {
            if var state = snapshot.windStates[key], state.charge < 1.0 {
                state.charge = min(1.0, state.charge + dt / RiverConstants.windCooldownSeconds)
                snapshot.windStates[key] = state
            }
        }

        if snapshot.phase == .arrived {
            snapshot.shoreElapsedTime += dt
            snapshot.surgeEnergy = max(0, snapshot.surgeEnergy - dt * 1.5)
            snapshot.boatSpeed = 0
            return
        }

        // Smoothly steer boat heading toward steerInput
        let targetHeading = snapshot.steerInput * RiverConstants.maxHeadingRadians
        let headingLerp = min(1.0, dt * 10.0)
        snapshot.boatHeading += (targetHeading - snapshot.boatHeading) * headingLerp

        // Evaluate upcoming/glowing gates
        updateGateStatesBeforeMove()

        // Determine forward speed
        let forwardSpeed: Double
        if snapshot.isWaitingAtGate && snapshot.surgeEnergy < 0.15 {
            forwardSpeed = 0.0
        } else {
            let surgeSpeed = snapshot.surgeEnergy * 0.92
            forwardSpeed = RiverConstants.baseDriftSpeed + surgeSpeed
        }
        snapshot.boatSpeed = forwardSpeed

        // Move boat forward and laterally
        snapshot.boatX += forwardSpeed * dt
        let lateralSpeed = sin(snapshot.boatHeading) * RiverConstants.lateralSpeedFactor
        // Even while paused at a gate, child can still adjust steering slightly!
        let lateralMultiplier = snapshot.isWaitingAtGate ? 0.55 : 1.0
        snapshot.boatY += lateralSpeed * lateralMultiplier * dt
        snapshot.boatY = max(RiverConstants.minRiverY, min(RiverConstants.maxRiverY, snapshot.boatY))

        // Decay surge energy smoothly
        if snapshot.surgeEnergy > 0 {
            let decayRate = snapshot.surgeEnergy > 0.8 ? 0.82 : 1.15
            snapshot.surgeEnergy = max(0, snapshot.surgeEnergy - decayRate * dt)
        }
        if snapshot.surgeEnergy < 0.05 {
            snapshot.activeGustStack = 0
        }

        // Check gate crossing & misses after move
        updateGateStatesAfterMove()

        // Update wake trail
        updateWake()

        // Update camera so big gusts carry boat across the center seam (x = 1.0) onto the right iPad,
        // and then the river smoothly scrolls forward so the boat returns to the left iPad home zone.
        updateCamera(dt: dt)

        // Check shore arrival
        if snapshot.boatX >= snapshot.shoreX {
            snapshot.boatX = snapshot.shoreX
            snapshot.phase = .arrived
            snapshot.shoreElapsedTime = 0
            snapshot.isWaitingAtGate = false
            emit(.shoreArrived, intensity: Double(snapshot.gatesPassed) / 3.0)
        }
    }

    // MARK: - Private Helpers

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
                if gate.contains(y: snapshot.boatY) && snapshot.surgeEnergy > 0.25 {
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

        // During a big surge, camera lags behind gently so the boat visibly crosses the center seam (screenX > 1.0)
        // onto the right iPad. Once surge calms down, camera smoothly glides forward to bring boat back left.
        let followRate: Double
        if snapshot.surgeEnergy > 0.45 {
            followRate = 0.55
        } else {
            // Avoid letting the boat stall right on the center seam [0.90, 1.12]
            let currentScreenX = snapshot.boatX - snapshot.cameraX
            if currentScreenX > 0.85 && currentScreenX < 1.18 {
                followRate = 2.8
            } else {
                followRate = 1.65
            }
        }

        let alpha = min(1.0, dt * followRate)
        snapshot.cameraX += (desiredCameraX - snapshot.cameraX) * alpha

        // Clamp so boat never leaves the right screen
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

    // MARK: - Gate Generation

    private static func generateGates(rng: inout UInt64, isFirstDualRun: Bool) -> [RiverGate] {
        let positions: [Double] = [2.1, 4.35, 6.6]
        var gates: [RiverGate] = []
        var previousY: Double = 0.5

        for (idx, x) in positions.enumerated() {
            let y: Double
            let width: Double
            if idx == 0 && isFirstDualRun {
                // First run after pairing two iPads: first gate wider and closer to center
                let offset = (nextUnitDouble(&rng) - 0.5) * 0.12
                y = 0.5 + offset
                width = RiverConstants.gateFirstDualWidth
            } else {
                // Pick a varied vertical lane between 0.30 and 0.70 so there is always room around gates
                var candidate = 0.30 + nextUnitDouble(&rng) * 0.40
                if abs(candidate - previousY) < 0.14 {
                    candidate = previousY > 0.5 ? 0.32 : 0.68
                }
                y = candidate
                width = RiverConstants.gateNormalWidth
            }
            previousY = y
            gates.append(RiverGate(id: idx + 1, x: x, centerY: y, width: width, status: .upcoming))
        }
        return gates
    }

    private static func nextUnitDouble(_ state: inout UInt64) -> Double {
        // xorshift64*
        state ^= state >> 12
        state ^= state << 25
        state ^= state >> 27
        let value = state &* 2685821657736338717
        return Double(value >> 11) / Double(1 << 53)
    }
}
