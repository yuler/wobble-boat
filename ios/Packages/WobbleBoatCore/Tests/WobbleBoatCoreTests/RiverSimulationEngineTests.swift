import XCTest
@testable import WobbleBoatCore

final class RiverSimulationEngineTests: XCTestCase {

    func testFirstDualRunMakesFirstGateWiderAndCloserToCenter() {
        let engine = RiverSimulationEngine(seed: 42, isDualScreen: true, isFirstDualRun: true)
        XCTAssertEqual(engine.snapshot.gates.count, 3)
        let first = engine.snapshot.gates[0]
        XCTAssertEqual(first.width, RiverConstants.gateFirstDualWidth, accuracy: 0.001)
        XCTAssertTrue(abs(first.centerY - 0.5) <= 0.07)
    }

    func testBoatWaitsAtGlowingGateAndSurgesAcrossSeamOnWind() {
        let engine = RiverSimulationEngine(seed: 100, isDualScreen: true, isFirstDualRun: true)
        engine.setWindPeers(["phone-wind-1"])

        let gate1 = engine.snapshot.gates[0]
        // Steer toward gate1.centerY and drift until waiting at glowing gate
        var reachedWaiting = false
        for _ in 0..<400 {
            let dy = gate1.centerY - engine.snapshot.boatY
            engine.updateSteerInput(max(-1, min(1, dy * 6.0)))
            engine.step(dt: 0.05)
            if engine.snapshot.isWaitingAtGate {
                reachedWaiting = true
                break
            }
        }
        XCTAssertTrue(reachedWaiting, "Boat should stop and wait at glowing gate when aligned")
        XCTAssertEqual(engine.snapshot.gates[0].status, .glowing)

        // Verify slow drift stays paused while waiting
        let xBeforeWait = engine.snapshot.boatX
        engine.step(dt: 0.1)
        XCTAssertEqual(engine.snapshot.boatX, xBeforeWait, accuracy: 0.001)

        // Trigger wind!
        let fired = engine.triggerWind(from: "phone-wind-1")
        XCTAssertTrue(fired)

        // Step forward and check: gate passed, boat crosses seam (screenX > 1.0), then returns left
        var crossedSeamOntoRightIPad = false
        for _ in 0..<140 {
            engine.step(dt: 0.05)
            let screenX = engine.snapshot.boatX - engine.snapshot.cameraX
            if screenX > 1.05 {
                crossedSeamOntoRightIPad = true
            }
        }
        XCTAssertEqual(engine.snapshot.gates[0].status, .passed)
        XCTAssertEqual(engine.snapshot.gatesPassed, 1)
        XCTAssertTrue(crossedSeamOntoRightIPad, "Big gust should carry boat past seam (screenX > 1.0) onto right iPad")

        // After surge subsides, boat should settle back onto left iPad (< 0.90)
        let settledScreenX = engine.snapshot.boatX - engine.snapshot.cameraX
        XCTAssertLessThan(settledScreenX, 0.90, "Boat should return to left iPad after river catches up")
    }

    func testUnalignedBoatMissesGateAndStillReachesShore() {
        let engine = RiverSimulationEngine(seed: 7, isDualScreen: false, isFirstDualRun: false)
        engine.setWindPeers(["phone-wind-1"])

        // Always steer away from the next upcoming/glowing gate so none are aligned
        for _ in 0..<2000 {
            if let nextGate = engine.snapshot.gates.first(where: { $0.status == .upcoming || $0.status == .glowing }) {
                let avoidDir: Double = nextGate.centerY >= 0.5 ? -1.0 : 1.0
                engine.updateSteerInput(avoidDir)
            }
            engine.step(dt: 0.05)
            if engine.snapshot.phase == .arrived {
                break
            }
        }

        XCTAssertEqual(engine.snapshot.gates[0].status, .missed)
        XCTAssertEqual(engine.snapshot.gatesPassed, 0)
        XCTAssertEqual(engine.snapshot.phase, .arrived)
        XCTAssertGreaterThan(engine.snapshot.celebrationDuration, 0)
    }

    func testWindCooldownPerDeviceAndMultiPhoneStacking() {
        let engine = RiverSimulationEngine(seed: 9, isDualScreen: true)
        engine.setWindPeers(["wind-A", "wind-B"])

        // First shake from A succeeds
        XCTAssertTrue(engine.triggerWind(from: "wind-A"))
        let energyAfterA = engine.snapshot.surgeEnergy

        // Immediate second shake from A fails (cooldown ~1s) and increments wiggle
        XCTAssertFalse(engine.triggerWind(from: "wind-A"))
        XCTAssertEqual(engine.snapshot.windStates["wind-A"]?.smallWiggleCount, 1)

        // Simultaneous shake from B succeeds and stacks!
        XCTAssertTrue(engine.triggerWind(from: "wind-B"))
        XCTAssertGreaterThan(engine.snapshot.surgeEnergy, energyAfterA)
        XCTAssertEqual(engine.snapshot.activeGustStack, 2)

        // After 1.05s, A is refilled and can fire again
        for _ in 0..<22 {
            engine.step(dt: 0.05)
        }
        XCTAssertTrue(engine.snapshot.windStates["wind-A"]?.isReady == true)
        XCTAssertTrue(engine.triggerWind(from: "wind-A"))
    }

    func testPauseFreezesSimulationAndResumeContinues() {
        let engine = RiverSimulationEngine(seed: 12)
        engine.step(dt: 0.1)
        let xPaused = engine.snapshot.boatX
        let tPaused = engine.snapshot.elapsedTime

        engine.setPaused(true)
        engine.step(dt: 0.5)
        XCTAssertEqual(engine.snapshot.boatX, xPaused)
        XCTAssertEqual(engine.snapshot.elapsedTime, tPaused)

        engine.setPaused(false)
        engine.step(dt: 0.1)
        XCTAssertGreaterThan(engine.snapshot.boatX, xPaused)
    }

    func testShakeOnShoreStartsNewRun() {
        let engine = RiverSimulationEngine(seed: 15)
        engine.setWindPeers(["wind-A"])
        for _ in 0..<2000 {
            if engine.snapshot.isWaitingAtGate {
                engine.triggerWind(from: "wind-A")
            }
            engine.step(dt: 0.05)
            if engine.snapshot.phase == .arrived { break }
        }
        XCTAssertEqual(engine.snapshot.phase, .arrived)
        let oldRunID = engine.snapshot.runID

        XCTAssertTrue(engine.triggerWind(from: "wind-A"))
        XCTAssertEqual(engine.snapshot.phase, .sailing)
        XCTAssertEqual(engine.snapshot.runID, oldRunID + 1)
    }
}
