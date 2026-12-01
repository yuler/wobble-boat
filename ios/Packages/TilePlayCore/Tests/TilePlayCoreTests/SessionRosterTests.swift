import XCTest
@testable import TilePlayCore

final class SessionRosterTests: XCTestCase {

    func testSingleIPadDefaultsToSingleScreenHost() {
        let roster = SessionRoster(localPeerID: "iPad-A", localFormFactor: .iPad, displayName: "iPad A")
        XCTAssertTrue(roster.isLocalHost)
        XCTAssertFalse(roster.isDualScreen)
        XCTAssertEqual(roster.localScreenSlot, .single)
        XCTAssertEqual(roster.hostPeerID, "iPad-A")
    }

    /// Regression test for the dual-left display bug:
    /// When two iPads connect symmetrically, they MUST agree on ONE host and assign
    /// strictly one `.left` and one `.right` — never both `.left`.
    func testTwoIPadsConnectingSymmetricallyAssignDistinctLeftAndRight() {
        var padA = SessionRoster(localPeerID: "iPad-100", localFormFactor: .iPad, displayName: "iPad A")
        var padB = SessionRoster(localPeerID: "iPad-200", localFormFactor: .iPad, displayName: "iPad B")

        padA.registerPeer(peerID: "iPad-200", formFactor: .iPad, displayName: "iPad B")
        padB.registerPeer(peerID: "iPad-100", formFactor: .iPad, displayName: "iPad A")

        // Both agree iPad-100 is the sole Host
        XCTAssertEqual(padA.hostPeerID, "iPad-100")
        XCTAssertEqual(padB.hostPeerID, "iPad-100")
        XCTAssertTrue(padA.isLocalHost)
        XCTAssertFalse(padB.isLocalHost)

        // Strictly one Left and one Right — never both Left!
        XCTAssertTrue(padA.isDualScreen)
        XCTAssertTrue(padB.isDualScreen)
        XCTAssertEqual(padA.localScreenSlot, .left)
        XCTAssertEqual(padB.localScreenSlot, .right)
        XCTAssertNotEqual(padA.localScreenSlot, padB.localScreenSlot)
    }

    func testSwapScreensFlipsLeftAndRightWithoutMigratingHost() {
        var host = SessionRoster(localPeerID: "iPad-100", localFormFactor: .iPad, displayName: "iPad A")
        var client = SessionRoster(localPeerID: "iPad-200", localFormFactor: .iPad, displayName: "iPad B")

        host.registerPeer(peerID: "iPad-200", formFactor: .iPad, displayName: "iPad B")
        client.registerPeer(peerID: "iPad-100", formFactor: .iPad, displayName: "iPad A")

        XCTAssertTrue(host.swapScreens())

        // Host authority stays on iPad-100, but viewports swapped!
        XCTAssertEqual(host.hostPeerID, "iPad-100")
        XCTAssertEqual(host.leftPeerID, "iPad-200")
        XCTAssertEqual(host.rightPeerID, "iPad-100")
        XCTAssertEqual(host.localScreenSlot, .right)

        // Sync snapshot to client iPad
        let snapshot = SessionStateSnapshot(
            hostPeerID: host.hostPeerID!,
            leftPeerID: host.leftPeerID,
            rightPeerID: host.rightPeerID,
            activeGame: host.activeGame,
            peers: host.peerSummaries,
            wobbleBoat: nil
        )
        client.applyAuthoritativeSnapshot(snapshot)

        XCTAssertEqual(client.hostPeerID, "iPad-100")
        XCTAssertFalse(client.isLocalHost)
        XCTAssertEqual(client.localScreenSlot, .left)
        XCTAssertNotEqual(host.localScreenSlot, client.localScreenSlot)
    }

    func testMidGameJoiningIPadBecomesRightDisplayWithoutStealingHost() {
        // iPad-999 has larger peerID, but is already playing Wobble Boat alone
        var playingPad = SessionRoster(localPeerID: "iPad-999", localFormFactor: .iPad, displayName: "Playing iPad")
        playingPad.activeGame = .wobbleBoat

        var joiningPad = SessionRoster(localPeerID: "iPad-001", localFormFactor: .iPad, displayName: "Joining iPad")

        playingPad.registerPeer(peerID: "iPad-001", formFactor: .iPad, displayName: "Joining iPad", remoteHasActiveGame: false)
        joiningPad.registerPeer(peerID: "iPad-999", formFactor: .iPad, displayName: "Playing iPad", remoteHasActiveGame: true)

        XCTAssertEqual(playingPad.hostPeerID, "iPad-999")
        XCTAssertEqual(joiningPad.hostPeerID, "iPad-999")
        XCTAssertEqual(playingPad.localScreenSlot, .left)
        XCTAssertEqual(joiningPad.localScreenSlot, .right)
    }

    func testDisconnectingSecondIPadFallsBackToSingleScreen() {
        var host = SessionRoster(localPeerID: "iPad-100", localFormFactor: .iPad, displayName: "iPad A")
        host.registerPeer(peerID: "iPad-200", formFactor: .iPad, displayName: "iPad B")
        XCTAssertEqual(host.localScreenSlot, .left)
        XCTAssertTrue(host.isDualScreen)

        host.removePeer("iPad-200")
        XCTAssertFalse(host.isDualScreen)
        XCTAssertEqual(host.localScreenSlot, .single)
        XCTAssertTrue(host.isLocalHost)
    }

    func testAppleWatchTakesOverExclusiveRoleAndDemotesSteerPhone() {
        var host = SessionRoster(localPeerID: "iPad-100", localFormFactor: .iPad, displayName: "Host")
        host.activeGame = .wobbleBoat
        host.registerPeer(peerID: "iPhone-1", formFactor: .iPhone, displayName: "Phone 1")

        _ = host.selectControllerRole(peerID: "iPhone-1", roleID: GameCatalog.wobbleBoatSteerRoleID)
        XCTAssertEqual(host.activePeerID(forRole: GameCatalog.wobbleBoatSteerRoleID), "iPhone-1")

        let updates = host.registerWatch(watchPeerID: "Watch-1")
        XCTAssertEqual(updates["Watch-1"] ?? nil, GameCatalog.wobbleBoatSteerRoleID)
        XCTAssertEqual(updates["iPhone-1"] ?? nil, GameCatalog.wobbleBoatWindRoleID)
        XCTAssertEqual(host.activePeerID(forRole: GameCatalog.wobbleBoatSteerRoleID), "Watch-1")
        XCTAssertTrue(host.isWatchHoldingPrimaryRole)
        XCTAssertEqual(host.peerIDs(forRole: GameCatalog.wobbleBoatWindRoleID), ["iPhone-1"])
    }

    func testWireCodecRoundTripsSessionSnapshotAndControllerInput() throws {
        let input = WireMessage.controllerInput(
            peerID: "iPhone-1",
            input: ControllerInput(gravityX: -0.45, gravityY: 0.2, action: .shake)
        )
        let data = try WireCodec.encode(input)
        let decoded = try WireCodec.decode(data)
        XCTAssertEqual(decoded, input)

        let swapData = try WireCodec.encode(.swapScreens)
        XCTAssertEqual(try WireCodec.decode(swapData), .swapScreens)
    }
}
