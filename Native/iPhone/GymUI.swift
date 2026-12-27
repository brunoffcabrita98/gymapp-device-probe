import SwiftUI
import UniformTypeIdentifiers

enum GymStyle {
    static let lime = Color(red: 0.78, green: 0.97, blue: 0.28)
    static let background = Color(red: 0.045, green: 0.055, blue: 0.065)
    static let card = Color(red: 0.10, green: 0.12, blue: 0.13)
}

struct PhoneView: View {
    @ObservedObject var link: ProbeLink
    @StateObject private var store = GymStore()
    @State private var workoutOpen = false
    @Environment(\.scenePhase) private var phase
    var body: some View {
        TabView {
            TrainingHome(workoutOpen: $workoutOpen).tabItem { Label("Treinar", systemImage: "dumbbell.fill") }
            NavigationStack { CatalogView() }.tabItem { Label("Exercícios", systemImage: "square.grid.2x2.fill") }
            HistoryView().tabItem { Label("Evolução", systemImage: "chart.xyaxis.line") }
            ProfileView(link: link).tabItem { Label("Perfil", systemImage: "person.crop.circle") }
        }.environmentObject(store).tint(GymStyle.lime).preferredColorScheme(.dark)
            .sheet(isPresented: $workoutOpen) { ActiveWorkoutView(link: link).environmentObject(store) }
            .alert("Não foi possível guardar", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                Button("OK") { store.error = nil }
            } message: { Text(store.error ?? "") }
            .onChange(of: phase) { value in if value == .active { link.refresh() } }
    }
}

struct GymCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View { VStack(alignment: .leading, spacing: 14) { content }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(GymStyle.card, in: RoundedRectangle(cornerRadius: 22)) }
}
struct Metric: View {
    var value: String
    var label: String
    var identifier: String = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 5) { Text(value).font(.title2.bold().monospacedDigit()).accessibilityIdentifier(identifier); Text(label).font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
struct ExerciseBadge: View {
    var exercise: Exercise
    var body: some View { Image(systemName: exercise.symbol).font(.title2).foregroundStyle(GymStyle.lime).frame(width: 56, height: 56).background(GymStyle.lime.opacity(0.10), in: RoundedRectangle(cornerRadius: 16)).accessibilityHidden(true) }
}
struct ExerciseRow: View {
    var exercise: Exercise
    var body: some View { HStack(spacing: 14) { ExerciseBadge(exercise: exercise); VStack(alignment: .leading, spacing: 5) { Text(exercise.name).font(.headline); Text("\(exercise.muscle) · \(exercise.equipment)").font(.caption).foregroundStyle(.secondary) } }.padding(.vertical, 4) }
}

struct TrainingHome: View {
    @EnvironmentObject var store: GymStore
    @Binding var workoutOpen: Bool
    @State private var editor = false
    private var weekSessions: [WorkoutSession] {
        let start = Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        return store.data.sessions.filter { $0.startedAt >= start }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(.caption).textCase(.uppercase).foregroundStyle(.secondary)
                            Text("O teu próximo\nmelhor treino.").font(.system(size: 34, weight: .bold, design: .rounded))
                        }
                        Spacer(); Image(systemName: "bolt.heart.fill").font(.system(size: 34)).foregroundStyle(GymStyle.lime)
                    }
                    GymCard {
                        Label("ESTA SEMANA", systemImage: "chart.bar.fill").font(.caption.bold()).foregroundStyle(GymStyle.lime)
                        HStack {
                            Metric(value: "\(weekSessions.count)", label: "treinos")
                            Metric(value: shortNumber(weekSessions.reduce(0) { $0 + $1.volume }), label: "kg de volume")
                            Metric(value: "\(weekSessions.reduce(0) { $0 + $1.completedSets })", label: "séries")
                        }
                    }
                    if let active = store.data.activeWorkout {
                        Button { workoutOpen = true } label: {
                            HStack {
                                Image(systemName: "play.circle.fill").font(.largeTitle)
                                VStack(alignment: .leading) { Text("Retomar treino").font(.headline); Text(active.name).font(.subheadline) }
                                Spacer(); Image(systemName: "arrow.up.right")
                            }.padding(20).foregroundStyle(.black).background(GymStyle.lime, in: RoundedRectangle(cornerRadius: 22))
                        }
                        .accessibilityIdentifier("resume-workout")
                    } else {
                        Button { store.startEmpty(); workoutOpen = store.data.activeWorkout != nil } label: { Label("Começar treino livre", systemImage: "play.fill").font(.headline).frame(maxWidth: .infinity).padding(19) }.buttonStyle(.borderedProminent).foregroundStyle(.black).clipShape(RoundedRectangle(cornerRadius: 18)).accessibilityIdentifier("start-free-workout")
                    }
                    HStack { Text("Os teus planos").font(.title2.bold()); Spacer(); Button { editor = true } label: { Image(systemName: "plus.circle.fill").font(.title2) }.accessibilityLabel("Criar plano").accessibilityIdentifier("create-plan") }
                    ForEach(store.data.plans) { plan in
                        NavigationLink { PlanDetail(planID: plan.id, workoutOpen: $workoutOpen) } label: {
                            GymCard {
                                HStack { Image(systemName: "figure.strengthtraining.traditional").font(.title).foregroundStyle(GymStyle.lime); Spacer(); Image(systemName: "arrow.up.right").foregroundStyle(.secondary) }
                                Text(plan.name).font(.title3.bold())
                                Text("\(plan.exerciseIDs.count) exercícios · \(muscles(plan.exerciseIDs))").font(.caption).foregroundStyle(.secondary)
                                if !plan.note.isEmpty { Text(plan.note).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
                            }
                        }.buttonStyle(.plain).accessibilityIdentifier("plan-row-\(plan.name)")
                    }
                    if store.data.plans.isEmpty { Text("Cria o teu primeiro plano ou começa um treino livre.").foregroundStyle(.secondary) }
                    Text("Os teus dados ficam neste iPhone. Podes exportar uma cópia no Perfil.").font(.caption).foregroundStyle(.secondary)
                }.padding(20)
            }.background(GymStyle.background).navigationTitle("GymApp").navigationBarTitleDisplayMode(.inline)
                .sheet(isPresented: $editor) { PlanEditor().environmentObject(store) }
        }
    }
    private func muscles(_ ids: [String]) -> String { Array(Set(ids.compactMap { ExerciseCatalog.find($0)?.muscle })).sorted().prefix(3).joined(separator: ", ") }
}

struct PlanDetail: View {
    @EnvironmentObject var store: GymStore
    var planID: UUID
    @Binding var workoutOpen: Bool
    @State private var edit = false
    var plan: WorkoutPlan? { store.data.plans.first { $0.id == planID } }
    var body: some View {
        Group {
            if let plan {
                List {
                    Section {
                        Text(plan.note.isEmpty ? "O teu plano, ao teu ritmo." : plan.note).foregroundStyle(.secondary)
                        Button { store.start(plan: plan); workoutOpen = store.data.activeWorkout != nil } label: { Label(store.data.activeWorkout == nil ? "Iniciar treino" : "Retomar treino em curso", systemImage: "play.fill") }.accessibilityIdentifier("plan-start")
                    }
                    Section("Exercícios · \(plan.exerciseIDs.count)") {
                        ForEach(plan.exerciseIDs, id: \.self) { id in if let exercise = ExerciseCatalog.find(id) { NavigationLink { ExerciseDetail(exercise: exercise) } label: { ExerciseRow(exercise: exercise) } } }
                    }
                }.navigationTitle(plan.name).toolbar { Button("Editar") { edit = true }.accessibilityIdentifier("plan-edit") }
                    .sheet(isPresented: $edit) { PlanEditor(existing: plan).environmentObject(store) }
            } else { Text("Este plano foi removido.") }
        }
    }
}
struct PlanEditor: View {
    @EnvironmentObject var store: GymStore
    @Environment(\.dismiss) private var dismiss
    var existing: WorkoutPlan?
    @State private var name = ""
    @State private var note = ""
    @State private var ids: [String] = []
    @State private var picker = false
    var body: some View {
        NavigationStack {
            List {
                Section("Plano") { TextField("Nome do plano", text: $name).accessibilityIdentifier("plan-name"); TextField("Notas / objetivo", text: $note, axis: .vertical) }
                Section("Exercícios · arrasta para ordenar") {
                    ForEach(ids, id: \.self) { id in if let exercise = ExerciseCatalog.find(id) { ExerciseRow(exercise: exercise) } }.onDelete { ids.remove(atOffsets: $0) }.onMove { ids.move(fromOffsets: $0, toOffset: $1) }
                    Button { picker = true } label: { Label("Adicionar exercício", systemImage: "plus") }.accessibilityIdentifier("plan-add-exercise")
                }
                if let existing { Section { Button("Eliminar plano", role: .destructive) { store.mutate { $0.plans.removeAll { $0.id == existing.id } }; dismiss() }.accessibilityIdentifier("plan-delete") } }
            }.navigationTitle(existing == nil ? "Novo plano" : "Editar plano").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Guardar") { save() }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || ids.isEmpty).accessibilityIdentifier("plan-save") }
                    ToolbarItem(placement: .bottomBar) { EditButton() }
                }
                .onAppear { if let existing, name.isEmpty { name = existing.name; note = existing.note; ids = existing.exerciseIDs } }
                .sheet(isPresented: $picker) { NavigationStack { CatalogView(selected: Set(ids)) { id in if !ids.contains(id) { ids.append(id) } } } }
        }
    }
    private func save() {
        let plan = WorkoutPlan(id: existing?.id ?? UUID(), name: name.trimmingCharacters(in: .whitespacesAndNewlines), note: note, exerciseIDs: ids)
        store.mutate { data in if let index = data.plans.firstIndex(where: { $0.id == plan.id }) { data.plans[index] = plan } else { data.plans.append(plan) } }
        if store.error == nil { dismiss() }
    }
}

struct CatalogView: View {
    @Environment(\.dismiss) private var dismiss
    var selected: Set<String> = []
    var onSelect: ((String) -> Void)?
    @State private var search = ""
    @State private var muscle = "Todos"
    @State private var equipment = "Todos"
    @State private var chosen: Set<String> = []
    private var filtered: [Exercise] { ExerciseCatalog.all.filter { (muscle == "Todos" || $0.muscle == muscle) && (equipment == "Todos" || $0.equipment == equipment) && (search.isEmpty || "\($0.name) \($0.muscle) \($0.equipment)".localizedStandardContains(search)) } }
    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(["Todos"] + Array(Set(ExerciseCatalog.all.map(\.muscle))).sorted(), id: \.self) { value in
                        Button { muscle = value } label: { Text(value).font(.subheadline.bold()).padding(.horizontal, 15).padding(.vertical, 10).background(muscle == value ? GymStyle.lime : GymStyle.card, in: Capsule()).foregroundStyle(muscle == value ? .black : .white) }
                    }
                }.padding(.horizontal, 20).padding(.vertical, 10)
            }
            HStack {
                Label("Equipamento", systemImage: "slider.horizontal.3").font(.caption).foregroundStyle(.secondary); Spacer()
                Picker("Equipamento", selection: $equipment) { ForEach(["Todos"] + Array(Set(ExerciseCatalog.all.map(\.equipment))).sorted(), id: \.self) { Text($0).tag($0) } }.tint(GymStyle.lime)
            }.padding(.horizontal, 20)
            List {
                Section("\(filtered.count) exercícios") {
                    ForEach(filtered) { exercise in
                        if let onSelect {
                            Button { onSelect(exercise.id); chosen.insert(exercise.id) } label: {
                                HStack { ExerciseRow(exercise: exercise); Spacer(); Image(systemName: selected.contains(exercise.id) || chosen.contains(exercise.id) ? "checkmark.circle.fill" : "plus.circle").foregroundStyle(GymStyle.lime) }
                            }.buttonStyle(.plain).disabled(selected.contains(exercise.id) || chosen.contains(exercise.id)).accessibilityIdentifier("pick-\(exercise.id)")
                        } else { NavigationLink { ExerciseDetail(exercise: exercise) } label: { ExerciseRow(exercise: exercise) } }
                    }
                }
                if filtered.isEmpty { Text("Sem resultados. Experimenta outro músculo ou equipamento.").foregroundStyle(.secondary) }
            }.listStyle(.plain).scrollContentBackground(.hidden)
        }.background(GymStyle.background).navigationTitle(onSelect == nil ? "Exercícios" : "Adicionar exercícios")
            .searchable(text: $search, prompt: "Nome, músculo ou equipamento")
            .toolbar { if onSelect != nil { Button("Concluir") { dismiss() }.accessibilityIdentifier("catalog-done") } }
    }
}

struct ExerciseDetail: View {
    @EnvironmentObject var store: GymStore
    let exercise: Exercise
    var records: ExerciseRecords { GymStats(sessions: store.data.sessions).records(for: exercise.id) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                GymCard { HStack { ExerciseBadge(exercise: exercise); VStack(alignment: .leading) { Text(exercise.muscle).font(.headline); Text(exercise.equipment).foregroundStyle(.secondary) } }; Text(exercise.name).font(.title.bold()) }
                Text("Os teus recordes").font(.title2.bold())
                GymCard {
                    HStack { Metric(value: shortNumber(records.maxWeight), label: "kg · maior carga"); Metric(value: "\(records.maxReps)", label: "repetições") }
                    Divider()
                    HStack { Metric(value: shortNumber(records.best1RM), label: "kg · 1RM estimado"); Metric(value: shortNumber(records.bestSetVolume), label: "kg · melhor série") }
                    Text("Melhor sessão: \(shortNumber(records.bestSessionVolume)) kg de volume. O 1RM é uma estimativa de Epley para séries até 12 repetições.").font(.caption).foregroundStyle(.secondary)
                }
                Text("Como executar").font(.title2.bold())
                ForEach(Array(exercise.instructions.enumerated()), id: \.offset) { index, text in HStack(alignment: .top, spacing: 14) { Text(String(index + 1)).font(.headline).foregroundStyle(GymStyle.lime).frame(width: 24); Text(text).font(.subheadline).foregroundStyle(.secondary) } }
                Label("Demonstração em vídeo ainda indisponível neste catálogo.", systemImage: "play.rectangle").font(.caption).foregroundStyle(.secondary)
                Text("As tuas notas").font(.title2.bold())
                TextField("Ajuste do banco, pega, técnica…", text: Binding(get: { store.data.exerciseNotes[exercise.id] ?? "" }, set: { value in store.mutate { $0.exerciseNotes[exercise.id] = value } }), axis: .vertical).lineLimit(3...7).padding().background(GymStyle.card, in: RoundedRectangle(cornerRadius: 16))
            }.padding(20)
        }.background(GymStyle.background).navigationTitle("Exercício").navigationBarTitleDisplayMode(.inline)
    }
}

struct ActiveWorkoutView: View {
    @EnvironmentObject var store: GymStore
    @ObservedObject var link: ProbeLink
    @Environment(\.dismiss) private var dismiss
    @State private var picker = false
    @State private var confirmFinish = false
    @State private var confirmCancel = false
    @State private var inactivity = false
    @State private var restSeconds = 90
    @State private var savedSession: WorkoutSession?
    @AppStorage("gym.lastSetAt") private var lastSetAt = 0.0
    @AppStorage("gym.inactivityAcknowledged") private var acknowledged = 0.0
    var body: some View {
        NavigationStack {
            Group {
                if let session = store.data.activeWorkout {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                GymCard {
                                    HStack {
                                        Label(session.pausedAt == nil ? "EM TREINO" : "EM PAUSA", systemImage: session.pausedAt == nil ? "circle.fill" : "pause.fill").font(.caption.bold()).foregroundStyle(GymStyle.lime)
                                        Spacer(); Text(durationText(session.duration(at: context.date))).font(.title2.bold().monospacedDigit())
                                    }
                                    HStack { Metric(value: "\(session.completedSets)", label: "séries concluídas"); Metric(value: shortNumber(session.volume), label: "kg de volume") }
                                    let remaining = max(0, restSeconds - Int(context.date.timeIntervalSince1970 - lastSetAt))
                                    if lastSetAt >= session.startedAt.timeIntervalSince1970 && remaining > 0 { HStack { Label("Descanso", systemImage: "timer"); Spacer(); Text("\(remaining) s").monospacedDigit() }.font(.headline).foregroundStyle(GymStyle.lime) }
                                }.onChange(of: Int(context.date.timeIntervalSince1970 / 30)) { _ in
                                    let anchor = max(session.startedAt.timeIntervalSince1970, max(lastSetAt, acknowledged))
                                    if session.pausedAt == nil && context.date.timeIntervalSince1970 - anchor > 900 { inactivity = true; acknowledged = context.date.timeIntervalSince1970 }
                                }
                            }
                            HStack {
                                Button { store.togglePause() } label: { Label(session.pausedAt == nil ? "Pausar" : "Retomar", systemImage: session.pausedAt == nil ? "pause.fill" : "play.fill") }.buttonStyle(.bordered)
                                Spacer()
                                Picker("Descanso", selection: $restSeconds) { Text("60 s").tag(60); Text("90 s").tag(90); Text("120 s").tag(120); Text("180 s").tag(180) }.pickerStyle(.menu)
                            }
                            if let rate = link.workout?.heartRate, let measured = link.workout?.measuredAt { Label("Watch · \(Int(rate)) bpm · amostra \(measured.formatted(date: .omitted, time: .shortened))", systemImage: "heart.fill").font(.caption).foregroundStyle(.secondary) }
                            ForEach(session.exercises) { exercise in SessionExerciseCard(exercise: exercise, editable: session.pausedAt == nil) { lastSetAt = Date.now.timeIntervalSince1970 } }
                            Button { picker = true } label: { Label("Adicionar exercício", systemImage: "plus.circle.fill").frame(maxWidth: .infinity).padding() }.buttonStyle(.bordered).accessibilityIdentifier("add-exercise")
                            TextField("Notas deste treino", text: Binding(get: { store.data.activeWorkout?.note ?? "" }, set: { value in store.mutate { $0.activeWorkout?.note = value } }), axis: .vertical).padding().background(GymStyle.card, in: RoundedRectangle(cornerRadius: 16))
                            Button { confirmFinish = true } label: { Text("Terminar treino").font(.headline).frame(maxWidth: .infinity).padding(14) }.buttonStyle(.borderedProminent).foregroundStyle(.black).disabled(session.completedSets == 0).accessibilityIdentifier("finish-workout")
                            Button("Descartar treino", role: .destructive) { confirmCancel = true }.frame(maxWidth: .infinity)
                            Text("O treino fica guardado em curso ao fechar este ecrã. O descanso e o aviso de inatividade são apresentados com este ecrã aberto.").font(.caption).foregroundStyle(.secondary)
                        }.padding(20)
                    }.background(GymStyle.background).navigationTitle(session.name)
                } else if let savedSession { SessionDetail(session: savedSession).accessibilityIdentifier("workout-summary") }
                else { Text("Sem treino em curso.") }
            }.navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(savedSession == nil ? "Minimizar" : "Concluir") { dismiss() } }
                    ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("OK") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } }
                }
                .sheet(isPresented: $picker) { NavigationStack { CatalogView(selected: Set(store.data.activeWorkout?.exercises.map(\.exerciseID) ?? [])) { store.addExercise($0) } }.environmentObject(store) }
                .confirmationDialog("Concluir e guardar o treino?", isPresented: $confirmFinish, titleVisibility: .visible) { Button("Guardar treino") { let id = store.data.activeWorkout?.id; store.finish(); if store.error == nil { savedSession = store.data.sessions.first { $0.id == id } } }.accessibilityIdentifier("save-workout") }
                .confirmationDialog("Descartar este treino e as suas séries?", isPresented: $confirmCancel, titleVisibility: .visible) { Button("Descartar treino", role: .destructive) { store.cancel(); dismiss() } }
                .alert("O treino já terminou?", isPresented: $inactivity) { Button("Continuar") {}; Button("Pausar") { store.togglePause() }; Button("Terminar") { confirmFinish = true } } message: { Text("Já passaram 15 minutos sem uma série concluída. Confirma se queres continuar.") }
        }
    }
}
struct SessionExerciseCard: View {
    @EnvironmentObject var store: GymStore
    let exercise: SessionExercise
    var editable: Bool
    var onCompleted: () -> Void
    var body: some View {
        GymCard {
            HStack {
                if let info = ExerciseCatalog.find(exercise.exerciseID) { NavigationLink { ExerciseDetail(exercise: info) } label: { ExerciseRow(exercise: info) }.buttonStyle(.plain) }
                Spacer(); Menu { Button("Remover exercício", role: .destructive) { store.removeExercise(exercise.id) } } label: { Image(systemName: "ellipsis").padding(8) }
            }
            HStack { Text("SÉRIE").frame(width: 42, alignment: .leading); Text("KG").frame(maxWidth: .infinity); Text("REPS").frame(maxWidth: .infinity); Image(systemName: "checkmark").frame(width: 40) }.font(.caption2.bold()).foregroundStyle(.secondary)
            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                EditableSetRow(exerciseID: exercise.id, catalogID: exercise.exerciseID, index: index, set: set, editable: editable, onCompleted: onCompleted)
            }
            Button { store.addSet(to: exercise.id) } label: { Label("Adicionar série", systemImage: "plus").font(.subheadline.bold()).frame(maxWidth: .infinity) }.disabled(!editable)
            TextField("Nota para este exercício", text: Binding(get: { exercise.note }, set: { value in store.mutate { data in guard let index = data.activeWorkout?.exercises.firstIndex(where: { $0.id == exercise.id }) else { return }; data.activeWorkout?.exercises[index].note = value } }), axis: .vertical).font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct EditableSetRow: View {
    @EnvironmentObject private var store: GymStore
    let exerciseID: UUID
    let catalogID: String
    let index: Int
    let set: SetEntry
    let editable: Bool
    let onCompleted: () -> Void
    @State private var input: EditableSetInput
    @FocusState private var focus: Field?
    private enum Field { case weight, reps }

    init(exerciseID: UUID, catalogID: String, index: Int, set: SetEntry, editable: Bool, onCompleted: @escaping () -> Void) {
        self.exerciseID = exerciseID
        self.catalogID = catalogID
        self.index = index
        self.set = set
        self.editable = editable
        self.onCompleted = onCompleted
        _input = State(initialValue: EditableSetInput(weight: set.weight, reps: set.reps))
    }

    var body: some View {
        HStack(spacing: 8) {
            Menu { Button("Remover série", role: .destructive) { store.deleteSet(exerciseID: exerciseID, setID: set.id) } } label: { Text("\(index + 1)").font(.headline).frame(width: 40, height: 42).foregroundStyle(.secondary) }
            TextField("0", text: Binding(get: { input.weightText }, set: { input.weightText = $0; persistEdit() }))
                .keyboardType(.decimalPad).focused($focus, equals: .weight)
                .multilineTextAlignment(.center).padding(10).background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityIdentifier("set-weight-\(catalogID)-\(index)")
            TextField("0", text: Binding(get: { input.repsText }, set: { input.repsText = $0; persistEdit() }))
                .keyboardType(.numberPad).focused($focus, equals: .reps)
                .multilineTextAlignment(.center).padding(10).background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityIdentifier("set-reps-\(catalogID)-\(index)")
            Button(action: toggleCompletion) {
                Image(systemName: set.completed ? "checkmark.circle.fill" : "circle").font(.title).foregroundStyle(set.completed ? GymStyle.lime : .gray).frame(width: 40)
            }.disabled(!editable || !input.canComplete)
                .accessibilityLabel(set.completed ? "Série concluída" : "Concluir série")
                .accessibilityIdentifier("complete-set-\(index)")
        }.disabled(!editable)
            .onChange(of: set.weight) { value in
                if focus != .weight && input.weight != value { input.weightText = EditableSetInput(weight: value, reps: set.reps).weightText }
            }
            .onChange(of: set.reps) { value in
                if focus != .reps && input.reps != value { input.repsText = String(value) }
            }
    }

    private var currentSet: SetEntry? {
        store.data.activeWorkout?.exercises.first { $0.id == exerciseID }?.sets.first { $0.id == set.id }
    }

    private func persistEdit() {
        guard let current = currentSet else { return }
        let changed = input.applyingEdit(to: current)
        if changed != current { store.updateSet(exerciseID: exerciseID, set: changed) }
    }

    private func toggleCompletion() {
        guard editable, input.canComplete, let current = currentSet else { return }
        var changed = input.applyingEdit(to: current)
        changed.completed = !current.completed
        store.updateSet(exerciseID: exerciseID, set: changed)
        if changed.completed && store.error == nil { onCompleted() }
    }
}
func shortNumber(_ number: Double) -> String { number.formatted(.number.precision(.fractionLength(0...1))) }
func durationText(_ seconds: TimeInterval) -> String { let value = max(0, Int(seconds)); return String(format: "%02d:%02d:%02d", value / 3600, value / 60 % 60, value % 60) }
