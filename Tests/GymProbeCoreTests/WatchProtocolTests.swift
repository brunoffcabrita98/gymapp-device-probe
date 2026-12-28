import Foundation
import XCTest
@testable import GymProbeCore

final class WatchProtocolTests: XCTestCase {
    private let sessionID = "11111111-1111-4111-8111-111111111111"

    func testSequenceAdvancesAfterPhoneCounterIsLostOrClockMovesBack() throws {
        let first = try XCTUnwrap(WatchCommandLedger.nextSequence(after: 0, now: Date(timeIntervalSince1970: 1700000000)))
        let afterReinstall = try XCTUnwrap(WatchCommandLedger.nextSequence(after: 0, now: Date(timeIntervalSince1970: 1700000001)))
        XCTAssertGreaterThan(afterReinstall, first)
        XCTAssertEqual(WatchCommandLedger.nextSequence(after: first, now: Date(timeIntervalSince1970: 1600000000)), first + 1)
        XCTAssertNil(WatchCommandLedger.nextSequence(after: Int64.max))
    }

    private func command(_ action: String = "start", sequence: Int64 = 1, session: String? = nil,
                         workout: String = "workout-42", at date: Date = Date()) throws -> ProbePacket {
        let value: [String: Any] = ["version": 1, "id": UUID().uuidString,
            "sentAt": date.timeIntervalSinceReferenceDate, "kind": "command", "message": "Comando de treino",
            "sessionID": session ?? sessionID, "workoutID": workout, "sequence": sequence, "action": action]
        return try JSONDecoder().decode(ProbePacket.self, from: JSONSerialization.data(withJSONObject: value))
    }

    func testCommandDeliveryIsIdempotentAfterLedgerReopen() throws {
        var ledger = WatchCommandLedger()
        let packet = try command()
        XCTAssertTrue(ledger.accept(packet, currentSessionID: nil, currentWorkoutID: nil))
        let bytes = try JSONEncoder().encode(ledger)
        var reopened = try JSONDecoder().decode(WatchCommandLedger.self, from: bytes)
        XCTAssertFalse(reopened.accept(packet, currentSessionID: sessionID, currentWorkoutID: "workout-42"))
        XCTAssertTrue(reopened.accept(try command("pause", sequence: 2), currentSessionID: sessionID, currentWorkoutID: "workout-42"))
        XCTAssertFalse(reopened.accept(packet, currentSessionID: sessionID, currentWorkoutID: "workout-42"))
    }

    func testEpochSequenceLargerThanInt32RoundTripsAndIsAccepted() throws {
        let value: Int64 = 1_800_000_000_000
        XCTAssertGreaterThan(value, Int64(Int32.max))
        let packet = try command(sequence: value)
        let decoded = try JSONDecoder().decode(ProbePacket.self, from: JSONEncoder().encode(packet))
        XCTAssertEqual(decoded.sequence, value)
        var ledger = WatchCommandLedger()
        XCTAssertTrue(ledger.accept(decoded, currentSessionID: nil, currentWorkoutID: nil))
        let reopened = try JSONDecoder().decode(WatchCommandLedger.self, from: JSONEncoder().encode(ledger))
        XCTAssertEqual(reopened.lastSequence, value)
    }

    func testOtherSessionAndWorkoutCannotControlActiveSession() throws {
        var ledger = WatchCommandLedger()
        XCTAssertFalse(ledger.accept(try command("pause", session: UUID().uuidString), currentSessionID: sessionID, currentWorkoutID: "workout-42"))
        XCTAssertFalse(ledger.accept(try command("associate", workout: "another-workout"), currentSessionID: sessionID, currentWorkoutID: "workout-42"))
        XCTAssertTrue(ledger.accept(try command("associate"), currentSessionID: sessionID, currentWorkoutID: nil))
    }

    func testDelayedStartAndCommandsFromFutureAreRejected() throws {
        let now = Date()
        var ledger = WatchCommandLedger()
        XCTAssertFalse(ledger.accept(try command(at: now.addingTimeInterval(-301)), currentSessionID: nil, currentWorkoutID: nil, now: now))
        XCTAssertFalse(ledger.accept(try command(at: now.addingTimeInterval(61)), currentSessionID: nil, currentWorkoutID: nil, now: now))
        XCTAssertTrue(ledger.accept(try command("associate", at: now.addingTimeInterval(-3600)), currentSessionID: nil, currentWorkoutID: nil, now: now))
    }

    func testClosedSessionCannotRestartAndIdleCannotPause() throws {
        var ledger = WatchCommandLedger()
        XCTAssertFalse(ledger.accept(try command("pause"), currentSessionID: nil, currentWorkoutID: nil))
        XCTAssertTrue(ledger.accept(try command(), currentSessionID: nil, currentWorkoutID: nil))
        XCTAssertTrue(ledger.accept(try command("finish", sequence: 2), currentSessionID: sessionID, currentWorkoutID: "workout-42"))
        XCTAssertFalse(ledger.accept(try command(sequence: 3), currentSessionID: nil, currentWorkoutID: nil))
        XCTAssertTrue(ledger.accept(try command(sequence: 3, session: UUID().uuidString), currentSessionID: nil, currentWorkoutID: nil))
    }

    func testMeasuredMetricsSurviveRoundTripWithoutInventingMissingSamples() throws {
        let date = Date()
        let packet = ProbePacket(kind: "workout", message: "Sessão em curso", sessionID: sessionID, sequence: 1,
            startedAt: date, state: "running", heartRate: 120, measuredAt: date, completedSets: 2,
            workoutID: "workout-42", averageBpm: 110, maxBpm: 140, activeEnergyKcal: 35.5, elapsedSeconds: 240)
        XCTAssertTrue(packet.isValid)
        XCTAssertEqual(try JSONDecoder().decode(ProbePacket.self, from: JSONEncoder().encode(packet)), packet)
        let noSamples = ProbePacket(kind: "workout", message: "Sem amostras", sessionID: sessionID,
            sequence: 2, startedAt: date, state: "running", completedSets: 0, elapsedSeconds: 0)
        XCTAssertTrue(noSamples.isValid)
        XCTAssertNil(noSamples.heartRate)
        XCTAssertNil(noSamples.averageBpm)
        XCTAssertNil(noSamples.activeEnergyKcal)
        let energyOnly = ProbePacket(kind: "workout", message: "Energia recolhida", sessionID: sessionID,
            sequence: 3, startedAt: date, state: "running", completedSets: 0, activeEnergyKcal: 2.5, elapsedSeconds: 30)
        XCTAssertTrue(energyOnly.isValid)
        XCTAssertNil(energyOnly.heartRate)
        XCTAssertNil(energyOnly.averageBpm)
        XCTAssertNil(energyOnly.maxBpm)
    }

    func testTerminalPacketCannotBeRevivedOrReassociated() {
        let date = Date()
        let ended = ProbePacket(kind: "workout", message: "Concluído", sessionID: sessionID, sequence: 2,
            startedAt: date, state: "ended", completedSets: 1, workoutID: "workout-42")
        let resumed = ProbePacket(kind: "workout", message: "Em curso", sessionID: sessionID, sequence: 3,
            startedAt: date, state: "running", completedSets: 1, workoutID: "workout-42")
        XCTAssertFalse(resumed.supersedes(ended))
        let changed = ProbePacket(kind: "workout", message: "Concluído", sessionID: sessionID, sequence: 4,
            startedAt: date, state: "ended", completedSets: 1, workoutID: "another-workout")
        XCTAssertFalse(changed.supersedes(ended))
    }

    func testOlderSensorSampleCannotReplaceNewerSampleWithHigherSequence() {
        let date = Date()
        let recent = ProbePacket(kind: "workout", message: "Em curso", sessionID: sessionID, sequence: 2,
            startedAt: date, state: "running", heartRate: 120, measuredAt: date.addingTimeInterval(30), completedSets: 1,
            workoutID: "workout-42", elapsedSeconds: 30)
        let delayed = ProbePacket(kind: "workout", message: "Em curso", sessionID: sessionID, sequence: 3,
            startedAt: date, state: "running", heartRate: 100, measuredAt: date.addingTimeInterval(20), completedSets: 1,
            workoutID: "workout-42", elapsedSeconds: 31)
        XCTAssertFalse(delayed.supersedes(recent))
    }
}
