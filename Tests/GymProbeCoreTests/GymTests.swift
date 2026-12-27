import Foundation
import XCTest
@testable import GymProbeCore

final class GymTests: XCTestCase {
    func testPlanAndActiveWorkoutSurviveJSONRoundTrip() throws {
        var data = GymData.initial
        data.activeWorkout = WorkoutSession(name: "Superior", exercises: [SessionExercise(exerciseID: "bench-press", sets: [SetEntry(weight: 45, reps: 8, completed: true)], note: "Banco 2")])
        data.measurements = [BodyMeasurement(weight: 72, waist: 80)]
        data.foods = [FoodEntry(name: "Almoço", calories: 650)]
        data.exerciseNotes["bench-press"] = "Apoio firme"
        let restored = try JSONDecoder().decode(GymData.self, from: JSONEncoder().encode(data)).validated()
        XCTAssertEqual(restored, data)
        XCTAssertEqual(restored.activeWorkout?.volume, 360)
        XCTAssertTrue(restored.sessions.isEmpty)
    }

    func testRecordsIgnorePlannedSetsAndAggregateExerciseWithinSession() {
        let first = SessionExercise(exerciseID: "bench-press", sets: [SetEntry(weight: 60, reps: 10, completed: true), SetEntry(weight: 200, reps: 50, completed: false)])
        let second = SessionExercise(exerciseID: "bench-press", sets: [SetEntry(weight: 80, reps: 1, completed: true)])
        let session = WorkoutSession(name: "Superior", endedAt: Date(), exercises: [first, second])
        let stats = GymStats(sessions: [session])
        let records = stats.records(for: "bench-press")
        XCTAssertEqual(stats.completedSets, 2)
        XCTAssertEqual(stats.totalVolume, 680)
        XCTAssertEqual(records.maxWeight, 80)
        XCTAssertEqual(records.maxReps, 10)
        XCTAssertEqual(records.best1RM, 80, accuracy: 0.001)
        XCTAssertEqual(records.bestSetVolume, 600)
        XCTAssertEqual(records.bestSessionVolume, 680)
        XCTAssertEqual(stats.muscleVolumes()["Peito"], 680)
        XCTAssertEqual(stats.records(for: "squat"), ExerciseRecords())
    }

    func testDurationExcludesCurrentAndPreviousPausesAndFreezesAtFinish() {
        let start = Date(timeIntervalSince1970: 1000)
        var session = WorkoutSession(name: "Inferior", startedAt: start, pausedAt: start.addingTimeInterval(100), pausedSeconds: 20)
        XCTAssertEqual(session.duration(at: start.addingTimeInterval(160)), 80)
        session.pausedAt = nil
        session.pausedSeconds = 80
        session.endedAt = start.addingTimeInterval(200)
        XCTAssertEqual(session.duration(at: start.addingTimeInterval(1000)), 120)
        XCTAssertEqual(session.duration(at: start.addingTimeInterval(-100)), 120)
    }

    func testEstimatedMaximumIgnoresSetsAboveTwelveRepetitions() {
        let shortSet = SetEntry(weight: 60, reps: 12, completed: true)
        let longSet = SetEntry(weight: 100, reps: 13, completed: true)
        let session = WorkoutSession(name: "Superior", endedAt: Date(), exercises: [SessionExercise(exerciseID: "bench-press", sets: [shortSet, longSet])])
        let records = GymStats(sessions: [session]).records(for: "bench-press")
        XCTAssertEqual(shortSet.estimated1RM, 84, accuracy: 0.001)
        XCTAssertEqual(longSet.estimated1RM, 0)
        XCTAssertEqual(records.best1RM, 84, accuracy: 0.001)
        XCTAssertEqual(records.maxWeight, 100)
        XCTAssertEqual(session.volume, 2020)
    }

    func testInvalidImportCannotBecomeAcceptedState() throws {
        var state = GymData.initial
        XCTAssertNoThrow(try state.validated())
        state.schemaVersion = 99
        XCTAssertThrowsError(try state.validated())
        state = GymData.initial
        state.plans[0].exerciseIDs.append("missing-exercise")
        XCTAssertThrowsError(try state.validated())
        state = GymData.initial
        state.activeWorkout = WorkoutSession(name: "Superior", exercises: [SessionExercise(exerciseID: "bench-press", sets: [SetEntry(weight: -20, reps: 8, completed: true)])])
        XCTAssertThrowsError(try state.validated())
        state = GymData.initial
        state.measurements = [BodyMeasurement(weight: .infinity)]
        XCTAssertThrowsError(try state.validated())
    }

    func testSeedContainsPlansButNoInventedHealthOrTrainingHistory() {
        let state = GymData.initial
        XCTAssertFalse(state.plans.isEmpty)
        XCTAssertTrue(state.sessions.isEmpty)
        XCTAssertTrue(state.measurements.isEmpty)
        XCTAssertTrue(state.foods.isEmpty)
        XCTAssertNil(state.activeWorkout)
        XCTAssertEqual(state.profile.calorieGoal, 0)
        XCTAssertEqual(state.profile.heightCM, 0)
        XCTAssertEqual(state.profile.goalWeightKG, 0)
        XCTAssertNoThrow(try state.validated())
        XCTAssertEqual(Set(ExerciseCatalog.all.map(\.id)).count, ExerciseCatalog.all.count)
        XCTAssertGreaterThanOrEqual(ExerciseCatalog.all.count, 20)
    }

    func testProfileFieldsCanBeConfiguredIndependently() {
        var state = GymData.initial
        state.profile.heightCM = 175
        XCTAssertNoThrow(try state.validated())
        state.profile.heightCM = 0
        state.profile.goalWeightKG = 75
        XCTAssertNoThrow(try state.validated())
        state.profile.goalWeightKG = 0
        state.profile.calorieGoal = 2200
        XCTAssertNoThrow(try state.validated())
        state.profile.heightCM = 1
        XCTAssertThrowsError(try state.validated())
    }

    private func recordSession(start: TimeInterval, weight: Double, reps: Int, completed: Bool = true) -> WorkoutSession {
        let date = Date(timeIntervalSince1970: start)
        let exercise = SessionExercise(exerciseID: "bench-press", sets: [SetEntry(weight: weight, reps: reps, completed: completed)])
        return WorkoutSession(name: "Superior", startedAt: date, endedAt: date.addingTimeInterval(600), exercises: [exercise])
    }

    func testFirstCompletedExerciseSetsBaselineWithoutCelebratedRecords() {
        let first = recordSession(start: 1000, weight: 60, reps: 8)
        let stats = GymStats(sessions: [first])
        XCTAssertTrue(stats.earnedRecords(in: first).isEmpty)
        // A marca absoluta continua disponível no detalhe do exercício.
        XCTAssertEqual(stats.records(for: "bench-press").maxWeight, 60)
        XCTAssertEqual(stats.records(for: "bench-press").maxReps, 8)
    }

    func testSecondSessionCelebratesImprovedLoadRepetitionsAndVolumes() {
        let first = recordSession(start: 1000, weight: 60, reps: 8)
        let second = recordSession(start: 2000, weight: 65, reps: 10)
        let records = GymStats(sessions: [second, first]).earnedRecords(in: second)
        XCTAssertEqual(records.count, 5)
        XCTAssertTrue(records.allSatisfy { $0.exerciseID == "bench-press" && $0.value > $0.previousValue })
        XCTAssertEqual(records.first { $0.metric == .maxWeight }?.value, 65)
        XCTAssertEqual(records.first { $0.metric == .maxWeight }?.previousValue, 60)
        XCTAssertEqual(records.first { $0.metric == .maxReps }?.value, 10)
        XCTAssertEqual(records.first { $0.metric == .maxReps }?.previousValue, 8)
        XCTAssertEqual(records.first { $0.metric == .setVolume }?.value, 650)
        XCTAssertEqual(records.first { $0.metric == .sessionVolume }?.previousValue, 480)
    }

    func testThirdSessionTyingExistingBestDoesNotCelebrateRecords() {
        let first = recordSession(start: 1000, weight: 60, reps: 8)
        let second = recordSession(start: 2000, weight: 65, reps: 10)
        let third = recordSession(start: 3000, weight: 65, reps: 10)
        XCTAssertTrue(GymStats(sessions: [third, first, second]).earnedRecords(in: third).isEmpty)
    }

    func testEarlierExerciseWithoutCompletedSetsDoesNotQualifyAsBaseline() {
        var earlier = recordSession(start: 1000, weight: 200, reps: 50, completed: false)
        earlier.exercises.append(SessionExercise(exerciseID: "squat", sets: [SetEntry(weight: 80, reps: 8, completed: true)]))
        let current = recordSession(start: 2000, weight: 60, reps: 8)
        XCTAssertTrue(GymStats(sessions: [earlier, current]).earnedRecords(in: current).isEmpty)
    }

    func testSimultaneousAndLaterSessionsDoNotQualifyAsPreviousBaseline() {
        let current = recordSession(start: 2000, weight: 60, reps: 8)
        let simultaneous = recordSession(start: 2000, weight: 40, reps: 6)
        let later = recordSession(start: 3000, weight: 40, reps: 6)
        XCTAssertTrue(GymStats(sessions: [later, current, simultaneous]).earnedRecords(in: current).isEmpty)
    }
}
