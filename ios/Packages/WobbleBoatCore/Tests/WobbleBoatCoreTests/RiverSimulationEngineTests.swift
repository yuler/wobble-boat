import XCTest
@testable import WobbleBoatCore

final class RiverSimulationEngineTests: XCTestCase {

    func testTenProgressiveLevelsExistWithIncreasingDifficulty() {
        XCTAssertEqual(LevelCatalog.all.count, 10)
        XCTAssertEqual(LevelCatalog.level(at: 0).name, "鸭鸭小浅溪")
        XCTAssertEqual(LevelCatalog.level(at: 9).name, "金色灯塔海湾")
        XCTAssertLessThan(LevelCatalog.level(at: 0).speedMultiplier, LevelCatalog.level(at: 9).speedMultiplier)
        XCTAssertLessThan(LevelCatalog.level(at: 0).rocks.count, LevelCatalog.level(at: 9).rocks.count)
    }

    func testBoatWaitsAtGlowingGateAndSurgesAcrossSeamOnWind() {
        let engine = RiverSimulationEngine(levelIndex: 0, isDualScreen: true)
        engine.setWindPeers(["phone-wind-1"])

        let gate1 = engine.snapshot.gates[0]
        var reachedWaiting = false
        for _ in 0..<500 {
            let dy = gate1.centerY - engine.snapshot.boatY
            engine.updateSteerInput(max(-1, min(1, dy * 6.0)))
            engine.step(dt: 0.05)
            if engine.snapshot.isWaitingAtGate {
                reachedWaiting = true
                break
            }
        }
        XCTAssertTrue(reachedWaiting)
        XCTAssertEqual(engine.snapshot.gates[0].status, .glowing)

        XCTAssertTrue(engine.triggerWind(from: "phone-wind-1"))

        var crossedSeam = false
        for _ in 0..<150 {
            engine.step(dt: 0.05)
            if engine.snapshot.boatX - engine.snapshot.cameraX > 1.05 {
                crossedSeam = true
            }
        }
        XCTAssertEqual(engine.snapshot.gates[0].status, .passed)
        XCTAssertTrue(crossedSeam)
        XCTAssertLessThan(engine.snapshot.boatX - engine.snapshot.cameraX, 0.90)
    }

    func testCopilotTapChargesPowerAndBurstsOnThirdTap() {
        let engine = RiverSimulationEngine(levelIndex: 0)
        engine.setWindPeers(["wind-1"])

        XCTAssertFalse(engine.triggerCopilotTap(from: "wind-1"))
        XCTAssertEqual(engine.snapshot.windStates["wind-1"]?.tapPower ?? 0, 0.34, accuracy: 0.01)

        XCTAssertFalse(engine.triggerCopilotTap(from: "wind-1"))
        XCTAssertEqual(engine.snapshot.windStates["wind-1"]?.tapPower ?? 0, 0.68, accuracy: 0.01)

        // Third tap reaches 100%, triggers burst and resets tapPower to 0
        XCTAssertTrue(engine.triggerCopilotTap(from: "wind-1"))
        XCTAssertEqual(engine.snapshot.windStates["wind-1"]?.tapPower ?? 1, 0.0, accuracy: 0.01)
        XCTAssertGreaterThan(engine.snapshot.surgeEnergy, 0.5)
    }

    func testRockCollisionTriggersShakeAndEvent() {
        // Level 2 (index 1) has a rock at x=3.1, y=0.74
        let engine = RiverSimulationEngine(levelIndex: 1)
        let targetRock = engine.snapshot.rocks[0]

        for _ in 0..<800 {
            let dy = targetRock.y - engine.snapshot.boatY
            engine.updateSteerInput(max(-1, min(1, dy * 8.0)))
            if engine.snapshot.isWaitingAtGate {
                engine.triggerWind(from: RiverConstants.fallbackWindPeerID)
            }
            engine.step(dt: 0.05)
            if engine.snapshot.rockHits > 0 { break }
        }

        XCTAssertGreaterThan(engine.snapshot.rockHits, 0)
        XCTAssertGreaterThan(engine.snapshot.cameraShake, 0.5)
        XCTAssertEqual(engine.snapshot.latestEvent?.kind, .rockHit)
    }

    func testWindCooldownAndMultiPhoneStacking() {
        let engine = RiverSimulationEngine(levelIndex: 0)
        engine.setWindPeers(["wind-A", "wind-B"])

        XCTAssertTrue(engine.triggerWind(from: "wind-A"))
        let energyAfterA = engine.snapshot.surgeEnergy

        XCTAssertFalse(engine.triggerWind(from: "wind-A"))
        XCTAssertEqual(engine.snapshot.windStates["wind-A"]?.smallWiggleCount, 1)

        XCTAssertTrue(engine.triggerWind(from: "wind-B"))
        XCTAssertGreaterThan(engine.snapshot.surgeEnergy, energyAfterA)
        XCTAssertEqual(engine.snapshot.activeGustStack, 2)
    }

    func testPauseFreezesAndResumeContinues() {
        let engine = RiverSimulationEngine(levelIndex: 0)
        engine.step(dt: 0.1)
        let xPaused = engine.snapshot.boatX

        engine.setPaused(true)
        engine.step(dt: 0.5)
        XCTAssertEqual(engine.snapshot.boatX, xPaused)

        engine.setPaused(false)
        engine.step(dt: 0.1)
        XCTAssertGreaterThan(engine.snapshot.boatX, xPaused)
    }
}
