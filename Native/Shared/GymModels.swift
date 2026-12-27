import Foundation

struct Exercise: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var muscle: String
    var equipment: String
    var symbol: String
    var instructions: [String]
}

enum ExerciseCatalog {
    // Textos originais. Não inclui vídeos ou imagens sujeitos a licença de terceiros.
    static let all: [Exercise] = [
        Exercise(id: "bench-press", name: "Supino com barra", muscle: "Peito", equipment: "Barra", symbol: "figure.strengthtraining.traditional", instructions: ["Apoia os pés no chão e mantém as omoplatas estáveis no banco.", "Desce a barra de forma controlada até perto do peito.", "Empurra sem perder o apoio e evita bloquear os cotovelos com força."]),
        Exercise(id: "incline-dumbbell", name: "Supino inclinado", muscle: "Peito", equipment: "Halteres", symbol: "dumbbell.fill", instructions: ["Ajusta o banco a uma inclinação confortável.", "Mantém os halteres alinhados com o peito e os pulsos firmes.", "Empurra para cima e regressa devagar à posição inicial."]),
        Exercise(id: "cable-fly", name: "Aberturas na polia", muscle: "Peito", equipment: "Polia", symbol: "figure.strengthtraining.traditional", instructions: ["Coloca as polias à altura confortável dos ombros.", "Mantém uma ligeira flexão nos cotovelos e aproxima as mãos à frente do peito.", "Abre os braços devagar sem forçar a amplitude dos ombros."]),
        Exercise(id: "push-up", name: "Flexões", muscle: "Peito", equipment: "Peso corporal", symbol: "figure.core.training", instructions: ["Apoia as mãos debaixo ou ligeiramente fora da linha dos ombros.", "Mantém o tronco alinhado enquanto aproximas o peito do chão.", "Empurra o chão e regressa sem deixar a bacia cair."]),
        Exercise(id: "lat-pulldown", name: "Puxada na polia", muscle: "Costas", equipment: "Polia", symbol: "figure.rower", instructions: ["Ajusta o apoio das pernas e segura a barra com firmeza.", "Puxa em direção à parte superior do peito, mantendo o tronco estável.", "Devolve a barra de forma controlada, sem impulsos."]),
        Exercise(id: "seated-row", name: "Remada sentada", muscle: "Costas", equipment: "Polia", symbol: "figure.rower", instructions: ["Senta-te com os pés apoiados e as costas numa posição confortável.", "Aproxima a pega do tronco conduzindo o movimento pelos cotovelos.", "Estende os braços devagar sem balançar o corpo."]),
        Exercise(id: "dumbbell-row", name: "Remada com haltere", muscle: "Costas", equipment: "Halteres", symbol: "dumbbell.fill", instructions: ["Apoia uma mão no banco e mantém a coluna estável.", "Puxa o haltere em direção à anca sem rodar o tronco.", "Desce com controlo e repete do outro lado."]),
        Exercise(id: "pull-up", name: "Elevações", muscle: "Costas", equipment: "Peso corporal", symbol: "figure.strengthtraining.traditional", instructions: ["Segura a barra com uma pega confortável e mantém o corpo estável.", "Eleva o tronco levando os cotovelos para baixo.", "Desce com controlo e usa assistência se necessário."]),
        Exercise(id: "squat", name: "Agachamento com barra", muscle: "Pernas", equipment: "Barra", symbol: "figure.strengthtraining.traditional", instructions: ["Coloca a barra de forma estável e afasta os pés numa posição confortável.", "Flete a anca e os joelhos mantendo os pés apoiados.", "Regressa à posição inicial com controlo e sem perder a estabilidade."]),
        Exercise(id: "leg-press", name: "Prensa de pernas", muscle: "Pernas", equipment: "Máquina", symbol: "figure.strengthtraining.functional", instructions: ["Ajusta o banco e apoia os pés na plataforma.", "Desce até uma amplitude em que a bacia permaneça apoiada.", "Empurra a plataforma de forma controlada, sem bloquear os joelhos."]),
        Exercise(id: "leg-extension", name: "Extensão de pernas", muscle: "Pernas", equipment: "Máquina", symbol: "figure.strengthtraining.functional", instructions: ["Alinha o eixo da máquina com os joelhos e ajusta o apoio.", "Estende as pernas sem levantar a bacia.", "Regressa devagar e evita embalar o peso."]),
        Exercise(id: "leg-curl", name: "Flexão de pernas", muscle: "Pernas", equipment: "Máquina", symbol: "figure.strengthtraining.functional", instructions: ["Ajusta os apoios e mantém a bacia estável.", "Flete os joelhos aproximando o apoio das pernas.", "Regressa lentamente sem deixar o peso cair."]),
        Exercise(id: "romanian-deadlift", name: "Peso morto romeno", muscle: "Posterior", equipment: "Barra", symbol: "figure.strengthtraining.traditional", instructions: ["Segura a barra perto das pernas, com os joelhos ligeiramente fletidos.", "Leva a anca para trás mantendo o tronco estável.", "Regressa estendendo a anca e mantendo a barra próxima do corpo."]),
        Exercise(id: "hip-thrust", name: "Elevação da anca", muscle: "Glúteos", equipment: "Barra", symbol: "figure.core.training", instructions: ["Apoia a parte superior das costas num banco estável.", "Eleva a anca com os pés apoiados e os joelhos alinhados.", "Desce com controlo sem forçar a zona lombar."]),
        Exercise(id: "lunge", name: "Afundos com halteres", muscle: "Pernas", equipment: "Halteres", symbol: "figure.walk", instructions: ["Segura os halteres ao lado do corpo.", "Dá um passo e desce mantendo o tronco estável.", "Empurra o chão para regressar e alterna o lado."]),
        Exercise(id: "calf-raise", name: "Elevação de gémeos", muscle: "Gémeos", equipment: "Máquina", symbol: "figure.walk", instructions: ["Apoia a parte anterior dos pés na plataforma e ajusta os apoios.", "Eleva os calcanhares sem dobrar os joelhos de forma brusca.", "Desce lentamente numa amplitude confortável."]),
        Exercise(id: "shoulder-press", name: "Press de ombros", muscle: "Ombros", equipment: "Halteres", symbol: "dumbbell.fill", instructions: ["Senta-te com o tronco apoiado e os halteres à altura dos ombros.", "Empurra os halteres para cima sem arquear as costas.", "Desce de forma controlada até uma amplitude confortável."]),
        Exercise(id: "lateral-raise", name: "Elevação lateral", muscle: "Ombros", equipment: "Halteres", symbol: "dumbbell.fill", instructions: ["Segura os halteres ao lado do corpo com os cotovelos ligeiramente fletidos.", "Eleva os braços lateralmente sem usar impulso.", "Desce devagar e mantém os ombros confortáveis."]),
        Exercise(id: "biceps-curl", name: "Curl de bíceps", muscle: "Bíceps", equipment: "Halteres", symbol: "dumbbell.fill", instructions: ["Mantém os cotovelos próximos do tronco.", "Flete os braços sem balançar o corpo.", "Desce os halteres lentamente mantendo os pulsos estáveis."]),
        Exercise(id: "triceps-pushdown", name: "Tríceps na polia", muscle: "Tríceps", equipment: "Polia", symbol: "figure.strengthtraining.traditional", instructions: ["Segura a pega e aproxima os cotovelos do tronco.", "Estende os braços sem deslocar os ombros.", "Regressa devagar mantendo controlo da carga."]),
        Exercise(id: "crunch", name: "Abdominais", muscle: "Abdominais", equipment: "Peso corporal", symbol: "figure.core.training", instructions: ["Deita-te com os joelhos fletidos e os pés apoiados.", "Eleva ligeiramente os ombros contraindo o abdómen, sem puxar o pescoço.", "Regressa ao chão de forma controlada."])
    ]
    static func find(_ id: String) -> Exercise? { all.first { $0.id == id } }
    static var muscles: [String] { Array(Set(all.map(\.muscle))).sorted() }
    static var equipment: [String] { Array(Set(all.map(\.equipment))).sorted() }
}

struct WorkoutPlan: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var note = ""
    var exerciseIDs: [String] = []
}

struct SetEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var weight: Double = 0
    var reps: Int = 10
    var completed = false
    var volume: Double { completed ? weight * Double(reps) : 0 }
    // Estimativa de Epley: não equivale a uma medição de força máxima.
    var estimated1RM: Double { completed && weight > 0 && (1...12).contains(reps) ? (reps == 1 ? weight : weight * (1 + Double(reps) / 30)) : 0 }
}

struct SessionExercise: Codable, Identifiable, Equatable {
    var id = UUID()
    var exerciseID: String
    var sets: [SetEntry] = [SetEntry(), SetEntry(), SetEntry()]
    var note = ""
    var volume: Double { sets.reduce(0) { $0 + $1.volume } }
}

struct WorkoutSession: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var startedAt = Date()
    var endedAt: Date?
    var pausedAt: Date?
    var pausedSeconds: Double = 0
    var exercises: [SessionExercise] = []
    var note = ""
    var completedSets: Int { exercises.flatMap(\.sets).filter(\.completed).count }
    var volume: Double { exercises.reduce(0) { $0 + $1.volume } }
    func duration(at date: Date = Date()) -> TimeInterval {
        let boundary = endedAt ?? date
        let currentPause = pausedAt.map { max(0, boundary.timeIntervalSince($0)) } ?? 0
        return max(0, boundary.timeIntervalSince(startedAt) - pausedSeconds - currentPause)
    }
}

struct BodyMeasurement: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var weight: Double
    var waist: Double?
}

struct FoodEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var name: String
    var calories: Int
}

struct UserProfile: Codable, Equatable {
    var heightCM: Double = 0
    var goalWeightKG: Double = 0
    var calorieGoal: Int = 0
}

struct GymData: Codable, Equatable {
    var schemaVersion = 1
    var plans: [WorkoutPlan] = []
    var sessions: [WorkoutSession] = []
    var activeWorkout: WorkoutSession?
    var measurements: [BodyMeasurement] = []
    var foods: [FoodEntry] = []
    var profile = UserProfile()
    var exerciseNotes: [String: String] = [:]

    static var initial: GymData {
        var value = GymData()
        value.plans = [
            WorkoutPlan(name: "Superior A", note: "Plano inicial editável", exerciseIDs: ["bench-press", "lat-pulldown", "shoulder-press", "biceps-curl", "triceps-pushdown"]),
            WorkoutPlan(name: "Inferior A", note: "Plano inicial editável", exerciseIDs: ["squat", "leg-press", "romanian-deadlift", "leg-curl", "calf-raise"])
        ]
        return value
    }

    func validated() throws -> GymData {
        guard schemaVersion == 1 else { throw GymDataError.invalid("Versão de dados não suportada.") }
        func unique<T: Hashable>(_ ids: [T]) -> Bool { Set(ids).count == ids.count }
        func validName(_ text: String) -> Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.count <= 200 }
        guard unique(plans.map(\.id)), unique(sessions.map(\.id)), unique(measurements.map(\.id)), unique(foods.map(\.id)),
              plans.allSatisfy({ validName($0.name) && unique($0.exerciseIDs) && $0.exerciseIDs.allSatisfy { ExerciseCatalog.find($0) != nil } }),
              profile.heightCM.isFinite, profile.heightCM == 0 || (50...260).contains(profile.heightCM),
              profile.goalWeightKG.isFinite, profile.goalWeightKG == 0 || (20...500).contains(profile.goalWeightKG),
              (0...20000).contains(profile.calorieGoal),
              measurements.allSatisfy({ $0.weight.isFinite && (20...500).contains($0.weight) && ($0.waist == nil || ($0.waist!.isFinite && (20...400).contains($0.waist!))) }),
              foods.allSatisfy({ validName($0.name) && (0...20000).contains($0.calories) }),
              exerciseNotes.keys.allSatisfy({ ExerciseCatalog.find($0) != nil }) else {
            throw GymDataError.invalid("O ficheiro contém valores ou identificadores inválidos.")
        }
        let workouts = sessions + (activeWorkout.map { [$0] } ?? [])
        guard unique(workouts.map(\.id)) else { throw GymDataError.invalid("Existem treinos repetidos.") }
        for workout in workouts {
            guard validName(workout.name), workout.pausedSeconds.isFinite, workout.pausedSeconds >= 0,
                  workout.endedAt == nil || workout.endedAt! >= workout.startedAt,
                  workout.pausedAt == nil || workout.pausedAt! >= workout.startedAt,
                  unique(workout.exercises.map(\.id)) else { throw GymDataError.invalid("Treino inválido.") }
            for exercise in workout.exercises {
                guard ExerciseCatalog.find(exercise.exerciseID) != nil, unique(exercise.sets.map(\.id)),
                      exercise.sets.allSatisfy({ $0.weight.isFinite && (0...2000).contains($0.weight) && (0...1000).contains($0.reps) && (!$0.completed || $0.reps > 0) }) else {
                    throw GymDataError.invalid("Série ou exercício inválido.")
                }
            }
        }
        guard sessions.allSatisfy({ $0.endedAt != nil }), activeWorkout?.endedAt == nil else {
            throw GymDataError.invalid("O estado do treino não é consistente.")
        }
        return self
    }
}

enum GymDataError: LocalizedError {
    case invalid(String)
    var errorDescription: String? { if case let .invalid(message) = self { return message }; return nil }
}

struct ExerciseRecords: Equatable {
    var maxWeight: Double = 0
    var maxReps: Int = 0
    var best1RM: Double = 0
    var bestSetVolume: Double = 0
    var bestSessionVolume: Double = 0
}

enum ExerciseRecordMetric: String, Equatable {
    case maxWeight, maxReps, estimated1RM, setVolume, sessionVolume
}

struct EarnedExerciseRecord: Equatable {
    let exerciseID: String
    let metric: ExerciseRecordMetric
    let value: Double
    let previousValue: Double
}

struct GymStats {
    let sessions: [WorkoutSession]
    var sessionCount: Int { sessions.count }
    var completedSets: Int { sessions.reduce(0) { $0 + $1.completedSets } }
    var totalVolume: Double { sessions.reduce(0) { $0 + $1.volume } }
    func records(for exerciseID: String) -> ExerciseRecords {
        var record = ExerciseRecords()
        for session in sessions {
            let exercises = session.exercises.filter { $0.exerciseID == exerciseID }
            record.bestSessionVolume = max(record.bestSessionVolume, exercises.reduce(0) { $0 + $1.volume })
            for set in exercises.flatMap(\.sets) where set.completed {
                record.maxWeight = max(record.maxWeight, set.weight)
                record.maxReps = max(record.maxReps, set.reps)
                record.best1RM = max(record.best1RM, set.estimated1RM)
                record.bestSetVolume = max(record.bestSetVolume, set.volume)
            }
        }
        return record
    }
    func earnedRecords(in session: WorkoutSession) -> [EarnedExerciseRecord] {
        let earlierSessions = sessions.filter { $0.startedAt < session.startedAt }
        let earlier = GymStats(sessions: earlierSessions)
        let current = GymStats(sessions: [session])
        var result: [EarnedExerciseRecord] = []
        for id in Set(session.exercises.map(\.exerciseID)).sorted() {
            let hasPreviousCompletedSet = earlierSessions.contains { previous in
                previous.exercises.contains { exercise in
                    exercise.exerciseID == id && exercise.sets.contains { $0.completed }
                }
            }
            guard hasPreviousCompletedSet else { continue }
            let prior = earlier.records(for: id)
            let now = current.records(for: id)
            func appendImprovement(_ metric: ExerciseRecordMetric, value: Double, previous: Double) {
                if value > previous {
                    result.append(EarnedExerciseRecord(exerciseID: id, metric: metric, value: value, previousValue: previous))
                }
            }
            appendImprovement(.maxWeight, value: now.maxWeight, previous: prior.maxWeight)
            appendImprovement(.maxReps, value: Double(now.maxReps), previous: Double(prior.maxReps))
            appendImprovement(.estimated1RM, value: now.best1RM, previous: prior.best1RM)
            appendImprovement(.setVolume, value: now.bestSetVolume, previous: prior.bestSetVolume)
            appendImprovement(.sessionVolume, value: now.bestSessionVolume, previous: prior.bestSessionVolume)
        }
        return result
    }
    func muscleVolumes() -> [String: Double] {
        var result: [String: Double] = [:]
        for exercise in sessions.flatMap(\.exercises) {
            guard let muscle = ExerciseCatalog.find(exercise.exerciseID)?.muscle else { continue }
            result[muscle, default: 0] += exercise.volume
        }
        return result
    }
}
