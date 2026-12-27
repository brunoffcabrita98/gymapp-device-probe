import Foundation
import XCTest
@testable import GymProbeCore

final class GymStoreTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    private func temporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("GymStoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        // Apenas a pasta UUID criada por este teste é removida.
        addTeardownBlock { try FileManager.default.removeItem(at: directory) }
        return directory
    }

    private func dataFile(in directory: URL) -> URL {
        directory.appendingPathComponent("gym-data-v1.json")
    }

    private func backupFiles(in directory: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("gym-before-import-") && $0.pathExtension == "json" }
    }

    @MainActor
    func testNontrivialWorkoutExportImportAndReopenPreservesCompleteState() async throws {
        let sourceDirectory = try temporaryDirectory()
        let targetDirectory = try temporaryDirectory()
        let sourceURL = dataFile(in: sourceDirectory)
        let targetURL = dataFile(in: targetDirectory)
        let source = GymStore(fileURL: sourceURL)
        XCTAssertNil(source.error)

        let plan = WorkoutPlan(name: "Superior personalizado", note: "Pega confortável", exerciseIDs: ["bench-press"])
        source.savePlan(plan)
        source.start(plan: plan)
        let exercise = try XCTUnwrap(source.data.activeWorkout?.exercises.first)
        let first = try XCTUnwrap(exercise.sets.first)
        let second = exercise.sets[1]
        source.updateSet(exerciseID: exercise.id, set: SetEntry(id: first.id, weight: 60, reps: 8, completed: true))
        source.updateSet(exerciseID: exercise.id, set: SetEntry(id: second.id, weight: 50, reps: 10, completed: true))
        source.deleteSet(exerciseID: exercise.id, setID: exercise.sets[2].id)
        source.mutate { state in
            state.activeWorkout?.startedAt = start
            state.activeWorkout?.note = "Banco ajustado antes de começar"
            state.activeWorkout?.exercises[0].note = "Movimento controlado"
            state.measurements.append(BodyMeasurement(date: start, weight: 72, waist: 80))
            state.foods.append(FoodEntry(date: start, name: "Almoço", calories: 650))
            state.profile = UserProfile(heightCM: 175, goalWeightKG: 75, calorieGoal: 2200)
        }
        source.setNote("Apoio firme dos pés", for: "bench-press")
        source.finish(at: start.addingTimeInterval(1800))
        XCTAssertNil(source.error)
        XCTAssertEqual(source.data.sessions.count, 1)
        XCTAssertEqual(source.data.sessions.first?.volume, 980)
        XCTAssertEqual(source.data.sessions.first?.completedSets, 2)

        // Inclui também o estado de um segundo treino ainda em curso.
        source.startEmpty()
        source.addExercise("squat")
        let expected = source.data
        let exported = try source.exportData()
        XCTAssertEqual(try JSONDecoder().decode(GymData.self, from: exported).validated(), expected)
        XCTAssertEqual(try JSONDecoder().decode(GymData.self, from: Data(contentsOf: sourceURL)), expected)

        let target = GymStore(fileURL: targetURL)
        let previousTarget = target.data
        try target.importData(exported)
        XCTAssertNil(target.error)
        XCTAssertEqual(target.data, expected)
        let backups = try backupFiles(in: targetDirectory)
        XCTAssertEqual(backups.count, 1)
        let backup = try XCTUnwrap(backups.first)
        XCTAssertEqual(try JSONDecoder().decode(GymData.self, from: Data(contentsOf: backup)), previousTarget)

        let reopened = GymStore(fileURL: targetURL)
        XCTAssertNil(reopened.error)
        XCTAssertEqual(reopened.data, expected)
        XCTAssertEqual(try reopened.exportData(), exported)
        XCTAssertNotNil(reopened.data.activeWorkout)
    }

    @MainActor
    func testInvalidJSONAndUnsupportedSchemaDoNotChangeStateOrDisk() async throws {
        let directory = try temporaryDirectory()
        let file = dataFile(in: directory)
        let store = GymStore(fileURL: file)
        let plan = WorkoutPlan(name: "Inferior personalizado", exerciseIDs: ["squat"])
        store.savePlan(plan)
        let baseline = store.data
        let baselineBytes = try Data(contentsOf: file)
        var unsupported = baseline
        unsupported.schemaVersion = 999
        let invalidImports = [Data("{\"schemaVersion\":".utf8), try JSONEncoder().encode(unsupported)]

        for bytes in invalidImports {
            XCTAssertThrowsError(try store.importData(bytes))
            XCTAssertEqual(store.data, baseline)
            XCTAssertEqual(try Data(contentsOf: file), baselineBytes)
            XCTAssertTrue(try backupFiles(in: directory).isEmpty)
        }
        let reopened = GymStore(fileURL: file)
        XCTAssertNil(reopened.error)
        XCTAssertEqual(reopened.data, baseline)
    }

    @MainActor
    func testCorruptFileIsProtectedUntilValidImportAndThenWritesResume() async throws {
        let directory = try temporaryDirectory()
        let file = dataFile(in: directory)
        let corruptBytes = Data("ficheiro incompleto {".utf8)
        try corruptBytes.write(to: file)
        let store = GymStore(fileURL: file)
        XCTAssertNotNil(store.error)
        let protectedState = store.data
        let refusedPlan = WorkoutPlan(name: "Plano recusado", exerciseIDs: ["lat-pulldown"])
        store.savePlan(refusedPlan)
        XCTAssertNotNil(store.error)
        XCTAssertEqual(store.data, protectedState)
        XCTAssertEqual(try Data(contentsOf: file), corruptBytes)
        XCTAssertThrowsError(try store.exportData())

        var valid = GymData.initial
        valid.measurements = [BodyMeasurement(date: start, weight: 72, waist: 80)]
        try store.importData(JSONEncoder().encode(valid))
        XCTAssertNil(store.error)
        XCTAssertEqual(store.data, valid)
        let backups = try backupFiles(in: directory)
        XCTAssertEqual(backups.count, 1)
        XCTAssertEqual(try Data(contentsOf: XCTUnwrap(backups.first)), corruptBytes)

        let newPlan = WorkoutPlan(name: "Plano recuperado", exerciseIDs: ["seated-row", "biceps-curl"])
        store.savePlan(newPlan)
        XCTAssertNil(store.error)
        XCTAssertTrue(store.data.plans.contains(newPlan))
        let reopened = GymStore(fileURL: file)
        XCTAssertNil(reopened.error)
        XCTAssertEqual(reopened.data, store.data)
        XCTAssertEqual(try JSONDecoder().decode(GymData.self, from: Data(contentsOf: file)).validated(), store.data)
    }

    @MainActor
    func testWriteFailureDoesNotPublishCandidateState() async throws {
        let directory = try temporaryDirectory()
        let blockingFile = directory.appendingPathComponent("parent-is-a-file")
        let sentinel = Data("conteúdo preservado".utf8)
        try sentinel.write(to: blockingFile)
        let impossibleDestination = blockingFile.appendingPathComponent("gym-data-v1.json")
        let store = GymStore(fileURL: impossibleDestination)
        XCTAssertNotNil(store.error)
        let baseline = store.data
        let candidate = WorkoutPlan(name: "Plano por guardar", exerciseIDs: ["leg-press"])

        store.savePlan(candidate)

        XCTAssertNotNil(store.error)
        XCTAssertEqual(store.data, baseline)
        XCTAssertFalse(store.data.plans.contains { $0.id == candidate.id })
        XCTAssertEqual(try Data(contentsOf: blockingFile), sentinel)
        XCTAssertFalse(FileManager.default.fileExists(atPath: impossibleDestination.path))
    }

    @MainActor
    func testPauseResumeAndFinishWhilePausedSurviveReopenWithoutDuplicateFinish() async throws {
        let directory = try temporaryDirectory()
        let file = dataFile(in: directory)
        let store = GymStore(fileURL: file)
        store.startEmpty()
        store.addExercise("bench-press")
        let exercise = try XCTUnwrap(store.data.activeWorkout?.exercises.first)
        let set = try XCTUnwrap(exercise.sets.first)
        store.updateSet(exerciseID: exercise.id, set: SetEntry(id: set.id, weight: 40, reps: 6, completed: true))
        store.mutate { $0.activeWorkout?.startedAt = start }
        let sessionID = try XCTUnwrap(store.data.activeWorkout?.id)
        store.togglePause(at: start.addingTimeInterval(60))

        let paused = GymStore(fileURL: file)
        XCTAssertNil(paused.error)
        XCTAssertEqual(paused.data.activeWorkout?.pausedAt, start.addingTimeInterval(60))
        XCTAssertEqual(paused.data.activeWorkout?.duration(at: start.addingTimeInterval(180)), 60)
        paused.togglePause(at: start.addingTimeInterval(180))

        let resumed = GymStore(fileURL: file)
        XCTAssertNil(resumed.data.activeWorkout?.pausedAt)
        XCTAssertEqual(resumed.data.activeWorkout?.pausedSeconds, 120)
        XCTAssertEqual(resumed.data.activeWorkout?.duration(at: start.addingTimeInterval(240)), 120)
        resumed.togglePause(at: start.addingTimeInterval(300))

        let finishing = GymStore(fileURL: file)
        XCTAssertEqual(finishing.data.activeWorkout?.pausedAt, start.addingTimeInterval(300))
        finishing.finish(at: start.addingTimeInterval(600))
        XCTAssertNil(finishing.error)
        XCTAssertNil(finishing.data.activeWorkout)
        let completed = try XCTUnwrap(finishing.data.sessions.first)
        XCTAssertEqual(completed.id, sessionID)
        XCTAssertEqual(completed.endedAt, start.addingTimeInterval(600))
        XCTAssertNil(completed.pausedAt)
        XCTAssertEqual(completed.pausedSeconds, 420)
        XCTAssertEqual(completed.duration(at: start.addingTimeInterval(1000)), 180)
        XCTAssertEqual(completed.volume, 240)

        let completedBytes = try Data(contentsOf: file)
        finishing.finish(at: start.addingTimeInterval(700))
        XCTAssertEqual(finishing.data.sessions, [completed])
        XCTAssertEqual(try Data(contentsOf: file), completedBytes)
        let reopened = GymStore(fileURL: file)
        XCTAssertNil(reopened.error)
        XCTAssertNil(reopened.data.activeWorkout)
        XCTAssertEqual(reopened.data.sessions, [completed])
    }
}
