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

        let secondClaim = roster.claimLeftIPad(peerID: "ipad-2", timestamp: 101.5)
        XCTAssertEqual(secondClaim["ipad-1"], .leftHost)
        XCTAssertEqual(secondClaim["ipad-2"], .rightDisplay)
        XCTAssertEqual(roster.riverDisplayMode, .dualLeft)
    }

    func testAppleWatchTakesOverSteerAndDemotesPhoneToWind() {
        var roster = SessionRoster(localPeerID: "ipad-1", localFormFactor: .iPad, displayName: "iPad 1")
        roster.registerPeer(peerID: "phone-1", formFactor: .iPhone, displayName: "Phone 1")
        roster.selectControllerRole(peerID: "phone-1", role: .steer)

        XCTAssertEqual(roster.activeSteerPeerID, "phone-1")
        XCTAssertFalse(roster.isWatchSteering)

        let updates = roster.registerWatchSteer(watchPeerID: "watch-1")
        XCTAssertEqual(updates["watch-1"], .steer)
        XCTAssertEqual(updates["phone-1"], .wind)
        XCTAssertEqual(roster.activeSteerPeerID, "watch-1")
        XCTAssertTrue(roster.isWatchSteering)
        XCTAssertEqual(roster.activeWindPeerIDs, ["phone-1"])
    }

    func testWireCodecRoundTrip() throws {
        let snapshot = RiverSimulationEngine(levelIndex: 3, theme: .origami, isDualScreen: true).snapshot
        let msg = WireMessage.stateSnapshot(snapshot)
        let data = try WireCodec.encode(msg)
        let decoded = try WireCodec.decode(data)
        XCTAssertEqual(decoded, msg)
    }
}
