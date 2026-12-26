import Foundation
import Combine

@MainActor
final class GymStore: ObservableObject {
    @Published var data = GymData.initial
    @Published var error: String?
    private let fileURL: URL
    private var canWrite = true

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("GymApp", isDirectory: true).appendingPathComponent("gym-data-v1.json")
        if FileManager.default.fileExists(atPath: self.fileURL.path) {
            do { data = try JSONDecoder().decode(GymData.self, from: Data(contentsOf: self.fileURL)).validated() }
            catch {
                canWrite = false
                self.error = "Não foi possível ler os dados locais. O ficheiro foi preservado. Restaura uma cópia de segurança válida. Detalhe: \(error.localizedDescription)"
            }
        } else { persist(data) }
    }

    func mutate(_ operation: (inout GymData) -> Void) {
        guard canWrite else { error = "Os dados locais estão protegidos após um erro de leitura. Restaura uma cópia válida antes de continuar."; return }
        var candidate = data
        operation(&candidate)
        do {
            _ = try candidate.validated()
            if persist(candidate) { data = candidate }
        } catch { self.error = error.localizedDescription }
    }

    @discardableResult private func persist(_ candidate: GymData) -> Bool {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let bytes = try encoder.encode(candidate)
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try bytes.write(to: fileURL, options: .atomic)
            return true
        } catch { self.error = "Não foi possível guardar: \(error.localizedDescription)"; return false }
    }

    func exportData() throws -> Data {
        guard canWrite else { throw GymDataError.invalid("Resolve o erro de leitura antes de exportar.") }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(data)
    }

    func importData(_ bytes: Data) throws {
        guard bytes.count <= 25 * 1024 * 1024 else { throw GymDataError.invalid("A cópia excede o limite de 25 MB.") }
        let restored = try JSONDecoder().decode(GymData.self, from: bytes).validated()
        // A importação substitui os dados apenas depois de preservar o ficheiro atual.
        if FileManager.default.fileExists(atPath: fileURL.path) {
            let backup = fileURL.deletingLastPathComponent().appendingPathComponent("gym-before-import-\(UUID().uuidString).json")
            try FileManager.default.copyItem(at: fileURL, to: backup)
        }
        guard persist(restored) else { throw GymDataError.invalid(error ?? "Falha ao restaurar.") }
        data = restored
        canWrite = true
        error = nil
    }

    func start(plan: WorkoutPlan) {
        guard data.activeWorkout == nil else { return }
        mutate { $0.activeWorkout = WorkoutSession(name: plan.name, exercises: plan.exerciseIDs.map { SessionExercise(exerciseID: $0) }, note: plan.note) }
    }
    func startEmpty() {
        guard data.activeWorkout == nil else { return }
        mutate { $0.activeWorkout = WorkoutSession(name: "Treino livre") }
    }
    func finish(at date: Date = Date()) {
        guard var workout = data.activeWorkout, workout.completedSets > 0 else { error = "Conclui pelo menos uma série antes de guardar o treino."; return }
        if let pause = workout.pausedAt { workout.pausedSeconds += max(0, date.timeIntervalSince(pause)); workout.pausedAt = nil }
        workout.endedAt = date
        mutate { $0.sessions.insert(workout, at: 0); $0.activeWorkout = nil }
    }
    func cancel() { mutate { $0.activeWorkout = nil } }
    func togglePause(at date: Date = Date()) {
        mutate {
            guard var workout = $0.activeWorkout else { return }
            if let pause = workout.pausedAt { workout.pausedSeconds += max(0, date.timeIntervalSince(pause)); workout.pausedAt = nil }
            else { workout.pausedAt = date }
            $0.activeWorkout = workout
        }
    }
    func addExercise(_ id: String) {
        guard ExerciseCatalog.find(id) != nil else { return }
        mutate { $0.activeWorkout?.exercises.append(SessionExercise(exerciseID: id)) }
    }
    func removeExercise(_ id: UUID) { mutate { $0.activeWorkout?.exercises.removeAll { $0.id == id } } }
    func addSet(to id: UUID) {
        mutate { state in
            guard let index = state.activeWorkout?.exercises.firstIndex(where: { $0.id == id }) else { return }
            let previous = state.activeWorkout!.exercises[index].sets.last
            state.activeWorkout!.exercises[index].sets.append(SetEntry(weight: previous?.weight ?? 0, reps: previous?.reps ?? 10))
        }
    }
    func updateSet(exerciseID: UUID, set: SetEntry) {
        mutate { state in
            guard let exercise = state.activeWorkout?.exercises.firstIndex(where: { $0.id == exerciseID }),
                  let index = state.activeWorkout?.exercises[exercise].sets.firstIndex(where: { $0.id == set.id }) else { return }
            state.activeWorkout!.exercises[exercise].sets[index] = set
        }
    }
    func deleteSet(exerciseID: UUID, setID: UUID) {
        mutate { state in
            guard let exercise = state.activeWorkout?.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
            state.activeWorkout!.exercises[exercise].sets.removeAll { $0.id == setID }
        }
    }
    func savePlan(_ plan: WorkoutPlan) {
        mutate { state in
            if let index = state.plans.firstIndex(where: { $0.id == plan.id }) { state.plans[index] = plan }
            else { state.plans.append(plan) }
        }
    }
    func deletePlan(_ id: UUID) { mutate { $0.plans.removeAll { $0.id == id } } }
    func setNote(_ note: String, for exerciseID: String) { mutate { $0.exerciseNotes[exerciseID] = note } }
}
