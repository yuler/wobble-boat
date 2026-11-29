import XCTest
@testable import WobbleBoatCore

final class SessionRosterTests: XCTestCase {

    func testSingleIPadIsHostDrawingFullRiver() {
        let roster = SessionRoster(localPeerID: "ipad-1", localFormFactor: .iPad, displayName: "iPad 1")
        XCTAssertTrue(roster.isLocalHost)
        XCTAssertEqual(roster.riverDisplayMode, .singleFull)
    }

    func testTwoIPadsBothClaimLeftLaterBecomesRight() {
        var roster = SessionRoster(localPeerID: "ipad-1", localFormFactor: .iPad, displayName: "iPad 1")
        roster.registerPeer(peerID: "ipad-2", formFactor: .iPad, displayName: "iPad 2")

        let firstClaim = roster.claimLeftIPad(peerID: "ipad-1", timestamp: 100.0)
        XCTAssertEqual(firstClaim["ipad-1"], .leftHost)
        XCTAssertEqual(firstClaim["ipad-2"], .rightDisplay)

        // Second iPad clicks "我在左边" later -> must stay rightDisplay
        let secondClaim = roster.claimLeftIPad(peerID: "ipad-2", timestamp: 101.5)
        XCTAssertEqual(secondClaim["ipad-1"], .leftHost)
        XCTAssertEqual(secondClaim["ipad-2"], .rightDisplay)
        XCTAssertEqual(roster.riverDisplayMode, .dualLeft)
    }

    func testLateJoiningIPadDuringActiveRiverBecomesRightWithoutStealingHost() {
        var roster = SessionRoster(localPeerID: "ipad-1", localFormFactor: .iPad, displayName: "iPad 1")
        roster.hasRiverStarted = true

        let assigned = roster.registerPeer(peerID: "ipad-2", formFactor: .iPad, displayName: "iPad 2")
        XCTAssertEqual(assigned.iPadRole, .rightDisplay)
        XCTAssertEqual(roster.riverDisplayMode, .dualLeft)

        // Right iPad leaves -> left iPad reverts to singleFull
        roster.removePeer("ipad-2")
        XCTAssertEqual(roster.riverDisplayMode, .singleFull)
    }

    func testOnlyOneSteerControllerAndNewPhonesDefaultToWind() {
        var roster = SessionRoster(localPeerID: "ipad-1", localFormFactor: .iPad, displayName: "iPad 1")
        roster.registerPeer(peerID: "phone-1", formFactor: .iPhone, displayName: "Phone 1")

        let firstUpdates = roster.selectControllerRole(peerID: "phone-1", role: .steer)
        XCTAssertEqual(firstUpdates["phone-1"], .steer)
        XCTAssertEqual(roster.activeSteerPeerID, "phone-1")

        // Second phone joins while steer is occupied -> auto-assigned wind
        let secondJoin = roster.registerPeer(peerID: "phone-2", formFactor: .iPhone, displayName: "Phone 2")
        XCTAssertEqual(secondJoin.controllerRole, .wind)
        XCTAssertEqual(roster.activeWindPeerIDs, ["phone-2"])

        // Second phone takes over steer -> first phone demoted to wind
        let takeover = roster.selectControllerRole(peerID: "phone-2", role: .steer)
        XCTAssertEqual(takeover["phone-2"], .steer)
        XCTAssertEqual(takeover["phone-1"], .wind)
        XCTAssertEqual(roster.activeSteerPeerID, "phone-2")
        XCTAssertEqual(roster.activeWindPeerIDs, ["phone-1"])
    }

    func testWireCodecRoundTrip() throws {
        let snapshot = RiverSimulationEngine(seed: 1).snapshot
        let msg = WireMessage.stateSnapshot(snapshot)
        let data = try WireCodec.encode(msg)
        let decoded = try WireCodec.decode(data)
        XCTAssertEqual(decoded, msg)
    }
}
