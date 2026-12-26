import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var store: GymStore
    @State private var date = Date()
    @State private var calendarOpen = false
    private var sessions: [WorkoutSession] { store.data.sessions.sorted { $0.startedAt > $1.startedAt } }
    private var displayed: [WorkoutSession] { calendarOpen ? sessions.filter { Calendar.current.isDate($0.startedAt, inSameDayAs: date) } : sessions }
    private var week: [WorkoutSession] {
        let start = Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        return sessions.filter { $0.startedAt >= start }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Cada série conta.").font(.system(size: 32, weight: .bold, design: .rounded))
                    GymCard {
                        Text("DESDE O PRIMEIRO DIA").font(.caption.bold()).foregroundStyle(GymStyle.lime)
                        HStack {
                            Metric(value: "\(sessions.count)", label: "treinos")
                            Metric(value: shortNumber(sessions.reduce(0) { $0 + $1.volume }), label: "kg de volume")
                            Metric(value: "\(sessions.reduce(0) { $0 + $1.completedSets })", label: "séries")
                        }
                    }
                    muscleBreakdown
                    HStack {
                        Text("O teu histórico").font(.title2.bold()); Spacer()
                        Button { calendarOpen.toggle() } label: { Image(systemName: calendarOpen ? "list.bullet" : "calendar").font(.title2) }.accessibilityLabel(calendarOpen ? "Mostrar todos os treinos" : "Filtrar por dia")
                    }
                    if calendarOpen {
                        GymCard {
                            DatePicker("Dia do treino", selection: $date, displayedComponents: .date).datePickerStyle(.graphical)
                            Text("\(displayed.count) treino(s) neste dia").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if displayed.isEmpty {
                        GymCard {
                            Image(systemName: "calendar.badge.clock").font(.largeTitle).foregroundStyle(GymStyle.lime)
                            Text(sessions.isEmpty ? "A tua história começa no próximo treino." : "Sem treinos neste dia.").font(.headline)
                            Text("Os treinos concluídos aparecem aqui com as séries, a duração e os teus recordes.").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    ForEach(displayed) { session in
                        NavigationLink { SessionDetail(session: session) } label: {
                            GymCard {
                                HStack { Text(session.startedAt.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary); Spacer(); Image(systemName: "arrow.up.right").foregroundStyle(GymStyle.lime) }
                                Text(session.name).font(.title3.bold())
                                HStack {
                                    Label("\(Int(session.duration() / 60)) min", systemImage: "clock")
                                    Spacer(); Text("\(shortNumber(session.volume)) kg"); Spacer(); Text("\(session.completedSets) séries")
                                }.font(.caption).foregroundStyle(.secondary)
                                let count = earnedRecords(session, in: sessions).count
                                if count > 0 { Label("\(count) novo(s) recorde(s)", systemImage: "trophy.fill").font(.caption.bold()).foregroundStyle(GymStyle.lime) }
                            }
                        }.buttonStyle(.plain)
                    }
                }.padding(20)
            }.background(GymStyle.background).navigationTitle("Evolução").navigationBarTitleDisplayMode(.inline)
        }
    }
    private var muscleBreakdown: some View {
        let volumes = GymStats(sessions: week).muscleVolumes().filter { $0.value > 0 }.sorted { $0.value > $1.value }
        let total = volumes.reduce(0) { $0 + $1.value }
        return GymCard {
            Text("Foco da semana").font(.headline)
            if volumes.isEmpty { Text("Conclui um treino para veres a distribuição por grupo muscular.").font(.subheadline).foregroundStyle(.secondary) }
            ForEach(volumes, id: \.key) { muscle, volume in
                VStack(spacing: 5) {
                    HStack { Text(muscle); Spacer(); Text("\(Int(volume / max(total, 1) * 100))% · \(shortNumber(volume)) kg").foregroundStyle(.secondary) }.font(.caption)
                    GeometryReader { geometry in
                        Capsule().fill(Color.white.opacity(0.06)).overlay(alignment: .leading) { Capsule().fill(GymStyle.lime).frame(width: geometry.size.width * volume / max(total, 1)) }
                    }.frame(height: 7)
                }
            }
            Text("Distribuição do volume de carga registada pelo músculo principal. Exercícios sem carga externa não acrescentam volume em kg.").font(.caption2).foregroundStyle(.secondary)
        }
    }
}

struct SessionDetail: View {
    @EnvironmentObject var store: GymStore
    let session: WorkoutSession
    private var records: [String] { earnedRecords(session, in: store.data.sessions) }
    private var shareText: String {
        "\(session.name) · GymApp\n\(session.startedAt.formatted(date: .abbreviated, time: .shortened))\n\(Int(session.duration() / 60)) min · \(shortNumber(session.volume)) kg de volume · \(session.completedSets) séries\n" + session.exercises.map { exercise in
            "\(ExerciseCatalog.find(exercise.exerciseID)?.name ?? exercise.exerciseID): " + exercise.sets.filter(\.completed).map { "\(shortNumber($0.weight)) kg × \($0.reps)" }.joined(separator: ", ")
        }.joined(separator: "\n")
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                GymCard {
                    Label("TREINO CONCLUÍDO", systemImage: "checkmark.seal.fill").font(.caption.bold()).foregroundStyle(GymStyle.lime)
                    Text(session.name).font(.title.bold())
                    Text(session.startedAt.formatted(date: .long, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                    HStack { Metric(value: "\(Int(session.duration() / 60))", label: "minutos"); Metric(value: shortNumber(session.volume), label: "kg de volume"); Metric(value: "\(session.completedSets)", label: "séries") }
                }
                if !records.isEmpty {
                    GymCard {
                        Label("Os teus novos recordes", systemImage: "trophy.fill").font(.headline).foregroundStyle(GymStyle.lime)
                        ForEach(records, id: \.self) { Text($0).font(.subheadline) }
                        Text("Comparação com treinos anteriores; a primeira marca também inicia um recorde.").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                ForEach(session.exercises) { exercise in
                    GymCard {
                        if let info = ExerciseCatalog.find(exercise.exerciseID) { NavigationLink { ExerciseDetail(exercise: info) } label: { ExerciseRow(exercise: info) }.buttonStyle(.plain) }
                        ForEach(Array(exercise.sets.filter(\.completed).enumerated()), id: \.element.id) { index, set in
                            HStack { Text("Série \(index + 1)").foregroundStyle(.secondary); Spacer(); Text("\(shortNumber(set.weight)) kg × \(set.reps)").fontWeight(.semibold); Image(systemName: "checkmark.circle.fill").foregroundStyle(GymStyle.lime) }.font(.subheadline)
                        }
                        if !exercise.note.isEmpty { Text(exercise.note).font(.caption).foregroundStyle(.secondary) }
                    }
                }
                if !session.note.isEmpty { GymCard { Text("Notas").font(.headline); Text(session.note).foregroundStyle(.secondary) } }
                ShareLink(item: shareText) { Label("Partilhar resumo", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity).padding() }.buttonStyle(.bordered)
            }.padding(20)
        }.background(GymStyle.background).navigationTitle("Resumo").navigationBarTitleDisplayMode(.inline)
    }
}

func earnedRecords(_ session: WorkoutSession, in all: [WorkoutSession]) -> [String] {
    let earlier = GymStats(sessions: all.filter { $0.startedAt < session.startedAt })
    let current = GymStats(sessions: [session])
    var result: [String] = []
    for id in Set(session.exercises.map(\.exerciseID)).sorted() {
        let prior = earlier.records(for: id)
        let now = current.records(for: id)
        let name = ExerciseCatalog.find(id)?.name ?? id
        if now.maxWeight > prior.maxWeight { result.append("\(name) · carga \(shortNumber(now.maxWeight)) kg") }
        if now.maxReps > prior.maxReps { result.append("\(name) · \(now.maxReps) repetições") }
        if now.best1RM > prior.best1RM { result.append("\(name) · 1RM estimado \(shortNumber(now.best1RM)) kg") }
        if now.bestSetVolume > prior.bestSetVolume { result.append("\(name) · série \(shortNumber(now.bestSetVolume)) kg") }
        if now.bestSessionVolume > prior.bestSessionVolume { result.append("\(name) · sessão \(shortNumber(now.bestSessionVolume)) kg") }
    }
    return result
}
