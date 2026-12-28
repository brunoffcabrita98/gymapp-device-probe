import Foundation
import XCTest
@testable import GymProbeCore

final class ProbePacketTests: XCTestCase {
    private let session = "11111111-1111-4111-8111-111111111111"

    private func fixture(sequence: Int64, state: String = "running", started: Double = 100,
                         sessionID: String? = nil, version: Int = 1, rate: Double? = nil) throws -> ProbePacket {
        var object: [String: Any] = ["version": version, "id": UUID().uuidString,
            "sentAt": started + Double(sequence), "kind": "workout", "message": "Sessão de diagnóstico",
            "sessionID": sessionID ?? session, "sequence": sequence,
            "startedAt": started, "state": state, "completedSets": 2]
        if let rate { object["heartRate"] = rate; object["measuredAt"] = started + Double(sequence) }
        return try JSONDecoder().decode(ProbePacket.self, from: JSONSerialization.data(withJSONObject: object))
    }

    func testRealPacketRoundTripPreservesReadingAndIdentity() throws {
        let packet = ProbePacket(kind: "workout", message: "Sessão em curso", sessionID: session,
            sequence: 1, startedAt: Date(), state: "running", heartRate: 96, measuredAt: Date(), completedSets: 3)
        let decoded = try JSONDecoder().decode(ProbePacket.self, from: JSONEncoder().encode(packet))
        XCTAssertEqual(decoded, packet)
        XCTAssertTrue(decoded.isValid)
    }

    func testDelayedReadingCannotReplaceTerminalPacket() throws {
        let finished = try fixture(sequence: 20, state: "ended")
        let delayed = try fixture(sequence: 19)
        XCTAssertFalse(delayed.supersedes(finished))
        XCTAssertTrue(finished.supersedes(delayed))
    }

    func testDuplicateTransferIsIgnored() throws {
        let packet = try fixture(sequence: 3)
        XCTAssertFalse(packet.supersedes(packet))
    }

    func testOlderSessionCannotReplaceNewSessionEvenWithHigherSequence() throws {
        let recent = try fixture(sequence: 2, started: 200, sessionID: UUID().uuidString)
        let old = try fixture(sequence: 100, started: 100)
        XCTAssertFalse(old.supersedes(recent))
        XCTAssertTrue(recent.supersedes(old))
    }

    func testRejectsUnknownProtocolAndInvalidHeartRate() throws {
        XCTAssertFalse(try fixture(sequence: 1, version: 2).isValid)
        XCTAssertFalse(try fixture(sequence: 1, rate: -5).isValid)
        XCTAssertFalse(try fixture(sequence: 0).isValid)
        XCTAssertFalse(try fixture(sequence: 1, state: "unknown").isValid)
    }

    func testMissingHeartRateIsNotReplacedByInventedValue() throws {
        let packet = try fixture(sequence: 1)
        XCTAssertTrue(packet.isValid)
        XCTAssertNil(packet.heartRate)
        XCTAssertNil(packet.measuredAt)
    }
}
