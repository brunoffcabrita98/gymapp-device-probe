import SwiftUI
import UniformTypeIdentifiers

struct ProfileView: View {
    @ObservedObject var link: ProbeLink
    @EnvironmentObject private var store: GymStore
    @State private var exporting = false
    @State private var importing = false
    @State private var document = GymBackupDocument()
    @State private var pendingImport: Data?
    @State private var feedback: String?
    private var usesOpenGym: Bool { Bundle.main.object(forInfoDictionaryKey: "GymAppFrontend") as? String == "opengym" }

    private var latest: BodyMeasurement? { store.data.measurements.max { $0.date < $1.date } }
    private var todayCalories: Int {
        store.data.foods.filter { Calendar.current.isDateInToday($0.date) }.reduce(0) { $0 + $1.calories }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("O teu progresso, à tua medida.")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                    NavigationLink { MeasurementsView() } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "scalemass.fill").font(.title2).foregroundStyle(GymStyle.lime).frame(width: 34)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Medições").font(.headline)
                                Text("Registar peso e cintura").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").foregroundStyle(GymStyle.lime)
                        }.padding(18).frame(maxWidth: .infinity, minHeight: 82, alignment: .leading)
                            .background(GymStyle.card, in: RoundedRectangle(cornerRadius: 18)).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("profile-measurements")
                    NavigationLink { CaloriesView() } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "fork.knife").font(.title2).foregroundStyle(GymStyle.lime).frame(width: 34)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Calorias e alimentação").font(.headline)
                                Text("\(todayCalories) kcal registadas hoje").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").foregroundStyle(GymStyle.lime)
                        }.padding(18).frame(maxWidth: .infinity, minHeight: 82, alignment: .leading)
                            .background(GymStyle.card, in: RoundedRectangle(cornerRadius: 18)).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("profile-food")
                    GymCard {
                        Label("OS TEUS OBJETIVOS", systemImage: "target").font(.caption.bold()).foregroundStyle(GymStyle.lime)
                        HStack {
                            Metric(value: latest.map { shortNumber($0.weight) } ?? "—", label: "peso atual · kg")
                            Metric(value: store.data.profile.goalWeightKG > 0 ? shortNumber(store.data.profile.goalWeightKG) : "—", label: "objetivo · kg")
                            Metric(value: store.data.profile.heightCM > 0 ? shortNumber(store.data.profile.heightCM) : "—", label: "altura · cm")
                        }
                        Text(store.data.profile.calorieGoal > 0 ? "Meta calórica: \(store.data.profile.calorieGoal) kcal/dia" : "Podes configurar os objetivos quando quiseres.")
                            .font(.caption).foregroundStyle(.secondary)
                        NavigationLink { ProfileGoalsView() } label: { Label("Editar objetivos", systemImage: "slider.horizontal.3").font(.subheadline.bold()) }
                    }
                    GymCard {
                        Label("DISPOSITIVOS", systemImage: "applewatch").font(.caption.bold()).foregroundStyle(GymStyle.lime)
                        NavigationLink { ConnectionView(link: link) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("Apple Watch e Saúde").font(.headline)
                                    Text(link.installed ? "Aplicação detetada no relógio" : "Instalação no relógio por confirmar").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer(); Image(systemName: "chevron.right")
                            }
                        }.buttonStyle(.plain)
                    }
                    GymCard {
                        Label("OS TEUS DADOS", systemImage: "externaldrive.fill").font(.caption.bold()).foregroundStyle(GymStyle.lime)
                        Text(usesOpenGym ? "Guarda aqui uma cópia das medições, alimentação, objetivos e dados da versão anterior." : "Os registos ficam neste iPhone. Guarda uma cópia antes de reinstalar ou mudar de telefone.").font(.subheadline).foregroundStyle(.secondary)
                        Button { prepareExport() } label: { Label(usesOpenGym ? "Exportar dados nativos JSON" : "Exportar cópia JSON", systemImage: "square.and.arrow.up").font(.subheadline.bold()) }
                        Button { importing = true } label: { Label("Restaurar uma cópia", systemImage: "square.and.arrow.down").font(.subheadline.bold()) }
                        Text(usesOpenGym ? "Para copiar os treinos atuais, usa a exportação nas definições do OpenGym. Guarda ambas as cópias antes de reinstalar." : "A cópia contém os teus treinos, alimentação e medições. Escolhe onde a guardas.").font(.caption).foregroundStyle(.secondary)
                    }
                    Text("GymApp \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") · \(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "")").font(.caption2).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }.padding(20)
            }.background(GymStyle.background).navigationTitle("Perfil").navigationBarTitleDisplayMode(.inline)
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "GymApp-\(Date.now.formatted(.iso8601.year().month().day().dateSeparator(.dash)))") { result in
            switch result {
            case .success: feedback = "Cópia de segurança exportada."
            case .failure(let error): feedback = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= 25 * 1024 * 1024 else { throw GymDataError.invalid("A cópia excede o limite de 25 MB.") }
                let bytes = try Data(contentsOf: url)
                _ = try JSONDecoder().decode(GymData.self, from: bytes).validated()
                pendingImport = bytes
            } catch { feedback = "Não foi possível abrir a cópia: \(error.localizedDescription)" }
        }
        .confirmationDialog(usesOpenGym ? "Substituir os dados nativos?" : "Substituir os dados deste iPhone?", isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }), titleVisibility: .visible) {
            Button("Substituir pelos dados da cópia", role: .destructive) { restore() }
            Button("Cancelar", role: .cancel) { pendingImport = nil }
        } message: {
            Text(usesOpenGym ? "Esta cópia substitui os dados GymApp nativos: medições, alimentação, objetivos e registos anteriores. Os treinos OpenGym são restaurados nas suas próprias definições. Exporta primeiro os dados atuais." : "Os planos, treinos, medições, alimentação e objetivos atuais serão substituídos. O ficheiro atual é preservado internamente; exporta uma cópia para poderes restaurá-lo através deste ecrã.")
        }
        .alert("Cópia de segurança", isPresented: Binding(get: { feedback != nil }, set: { if !$0 { feedback = nil } })) {
            Button("OK") { feedback = nil }
        } message: { Text(feedback ?? "") }
    }

    private func prepareExport() {
        do { document = GymBackupDocument(bytes: try store.exportData()); exporting = true }
        catch { feedback = error.localizedDescription }
    }
    private func restore() {
        guard let bytes = pendingImport else { return }
        pendingImport = nil
        do { try store.importData(bytes); feedback = "Cópia restaurada com sucesso." }
        catch { feedback = "Não foi possível restaurar: \(error.localizedDescription)" }
    }
}

private struct GymBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var bytes = Data()
    init(bytes: Data = Data()) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: bytes) }
}

private struct MeasurementsView: View {
    @EnvironmentObject private var store: GymStore
    @State private var adding = false
    @State private var deleting: BodyMeasurement?
    private var entries: [BodyMeasurement] { store.data.measurements.sorted { $0.date > $1.date } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                GymCard {
                    Label("EVOLUÇÃO DO CORPO", systemImage: "scalemass.fill").font(.caption.bold()).foregroundStyle(GymStyle.lime)
                    HStack {
                        Metric(value: entries.first.map { shortNumber($0.weight) } ?? "—", label: "último peso · kg")
                        Metric(value: entries.first?.waist.map { shortNumber($0) } ?? "—", label: "última cintura · cm")
                    }
                    if let first = entries.last, let last = entries.first, entries.count > 1 {
                        Text("Variação de peso: \(last.weight - first.weight > 0 ? "+" : "")\(shortNumber(last.weight - first.weight)) kg desde \(first.date.formatted(date: .abbreviated, time: .omitted)).").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Button { adding = true } label: { Label("Adicionar medição", systemImage: "plus").font(.headline).frame(maxWidth: .infinity).padding(10) }.buttonStyle(.borderedProminent).foregroundStyle(.black).accessibilityIdentifier("measurement-add")
                if entries.isEmpty { Text("Ainda não tens medições. Regista o peso para começares a acompanhar a evolução.").foregroundStyle(.secondary).padding(.vertical) }
                ForEach(entries) { entry in
                    GymCard {
                        HStack {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(entry.date.formatted(date: .abbreviated, time: .omitted)).font(.headline)
                                Text("\(shortNumber(entry.weight)) kg" + (entry.waist.map { " · cintura \(shortNumber($0)) cm" } ?? "")).font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("measurement-value")
                            }
                            Spacer()
                            Button(role: .destructive) { deleting = entry } label: { Image(systemName: "trash").padding(8) }.accessibilityLabel("Eliminar medição de \(entry.date.formatted(date: .abbreviated, time: .omitted))").accessibilityIdentifier("measurement-delete")
                        }
                    }
                }
            }.padding(20)
        }.background(GymStyle.background).navigationTitle("Medições").navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $adding) { MeasurementForm().environmentObject(store) }
            .confirmationDialog("Eliminar esta medição?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
                Button("Eliminar medição", role: .destructive) { if let id = deleting?.id { store.mutate { $0.measurements.removeAll { $0.id == id } } }; deleting = nil }.accessibilityIdentifier("measurement-delete-confirm")
                Button("Cancelar", role: .cancel) { deleting = nil }
            }
    }
}

private struct MeasurementForm: View {
    @EnvironmentObject private var store: GymStore
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var weight = ""
    @State private var waist = ""
    private var valid: Bool {
        guard let value = decimalInput(weight), (20...500).contains(value) else { return false }
        return waist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || decimalInput(waist).map { (20...400).contains($0) } == true
    }
    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Data", selection: $date, in: ...Date(), displayedComponents: .date)
                Section("Valores") {
                    TextField("Peso (kg)", text: $weight).keyboardType(.decimalPad).accessibilityIdentifier("measurement-weight")
                    TextField("Cintura (cm, opcional)", text: $waist).keyboardType(.decimalPad).accessibilityIdentifier("measurement-waist")
                }
                Section { Text("Regista os valores medidos por ti. A evolução da cintura é apresentada em centímetros.").font(.caption).foregroundStyle(.secondary) }
            }.navigationTitle("Nova medição").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Guardar") {
                            guard let value = decimalInput(weight) else { return }
                            let id = UUID()
                            store.mutate { $0.measurements.append(BodyMeasurement(id: id, date: date, weight: value, waist: decimalInput(waist))) }
                            if store.data.measurements.contains(where: { $0.id == id }) { dismiss() }
                        }.disabled(!valid).accessibilityIdentifier("measurement-save")
                    }
                }
        }.tint(GymStyle.lime).preferredColorScheme(.dark)
    }
}

private struct ProfileGoalsView: View {
    @EnvironmentObject private var store: GymStore
    @Environment(\.dismiss) private var dismiss
    @State private var height = ""
    @State private var goal = ""
    @State private var calories = ""
    private var valid: Bool {
        let emptyHeight = height.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let emptyGoal = goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let emptyCalories = calories.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let heightValid = emptyHeight || decimalInput(height).map { (50...260).contains($0) } == true
        let goalValid = emptyGoal || decimalInput(goal).map { (20...500).contains($0) } == true
        let caloriesValid = emptyCalories || Int(calories).map { (1...20000).contains($0) } == true
        return heightValid && goalValid && caloriesValid
    }
    var body: some View {
        Form {
            Section("Objetivos pessoais") {
                labeledInput("Altura · cm", text: $height, decimal: true)
                labeledInput("Peso pretendido · kg", text: $goal, decimal: true)
                labeledInput("Meta diária · kcal (opcional)", text: $calories, decimal: false)
            }
            Section { Text("Estes valores são definidos por ti. Cada campo pode ficar vazio para o manter por definir. A aplicação não calcula uma prescrição alimentar nem estima composição corporal a partir do peso.").font(.caption).foregroundStyle(.secondary) }
            Button("Guardar objetivos") {
                guard valid else { return }
                let height = decimalInput(height) ?? 0
                let goal = decimalInput(goal) ?? 0
                let calories = Int(calories) ?? 0
                let profile = UserProfile(heightCM: height, goalWeightKG: goal, calorieGoal: calories)
                store.mutate { $0.profile = profile }
                if store.data.profile == profile { dismiss() }
            }.disabled(!valid)
        }.navigationTitle("Objetivos").navigationBarTitleDisplayMode(.inline)
            .onAppear {
                height = store.data.profile.heightCM > 0 ? shortNumber(store.data.profile.heightCM) : ""
                goal = store.data.profile.goalWeightKG > 0 ? shortNumber(store.data.profile.goalWeightKG) : ""
                calories = store.data.profile.calorieGoal > 0 ? String(store.data.profile.calorieGoal) : ""
            }
    }
    private func labeledInput(_ label: String, text: Binding<String>, decimal: Bool) -> some View {
        HStack { Text(label); Spacer(); TextField(label, text: text).multilineTextAlignment(.trailing).keyboardType(decimal ? .decimalPad : .numberPad).frame(width: 100).accessibilityLabel(label) }
    }
}

private struct CaloriesView: View {
    @EnvironmentObject private var store: GymStore
    @State private var date = Date()
    @State private var adding = false
    @State private var deleting: FoodEntry?
    private var entries: [FoodEntry] { store.data.foods.filter { Calendar.current.isDate($0.date, inSameDayAs: date) }.sorted { $0.date < $1.date } }
    private var total: Int { entries.reduce(0) { $0 + $1.calories } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                DatePicker("Dia", selection: $date, displayedComponents: .date).datePickerStyle(.compact)
                GymCard {
                    Label("CALORIAS DO DIA", systemImage: "fork.knife").font(.caption.bold()).foregroundStyle(GymStyle.lime)
                    HStack { Metric(value: "\(total)", label: "kcal registadas", identifier: "food-total"); Metric(value: store.data.profile.calorieGoal > 0 ? "\(store.data.profile.calorieGoal)" : "Por definir", label: "meta · kcal") }
                    if store.data.profile.calorieGoal > 0 {
                        ProgressView(value: min(Double(total) / Double(store.data.profile.calorieGoal), 1)).tint(GymStyle.lime)
                        Text(total > store.data.profile.calorieGoal ? "\(total - store.data.profile.calorieGoal) kcal acima da meta definida." : "\(store.data.profile.calorieGoal - total) kcal até à meta definida.").font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("Define uma meta se quiseres acompanhar o consumo face a um objetivo.").font(.caption).foregroundStyle(.secondary)
                    }
                    NavigationLink(store.data.profile.calorieGoal > 0 ? "Alterar meta" : "Editar objetivos") { ProfileGoalsView() }.font(.subheadline.bold())
                }
                Button { adding = true } label: { Label("Registar alimento ou refeição", systemImage: "plus").font(.headline).frame(maxWidth: .infinity).padding(10) }.buttonStyle(.borderedProminent).foregroundStyle(.black).accessibilityIdentifier("food-add")
                if entries.isEmpty { Text("Ainda não existem alimentos registados neste dia.").foregroundStyle(.secondary).padding(.vertical) }
                ForEach(entries) { entry in
                    GymCard {
                        HStack {
                            VStack(alignment: .leading, spacing: 6) { Text(entry.name).font(.headline); Text("\(entry.calories) kcal").font(.subheadline).foregroundStyle(.secondary) }
                            Spacer()
                            Button(role: .destructive) { deleting = entry } label: { Image(systemName: "trash").padding(8) }.accessibilityLabel("Eliminar \(entry.name)").accessibilityIdentifier("food-delete-\(entry.name)")
                        }
                    }
                }
                Text("Os registos são manuais e não descontam calorias de exercício. Podes escolher outro dia para planear uma refeição.").font(.caption).foregroundStyle(.secondary)
            }.padding(20)
        }.background(GymStyle.background).navigationTitle("Alimentação").navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $adding) { FoodForm(date: date).environmentObject(store) }
            .confirmationDialog("Eliminar este registo alimentar?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
                Button("Eliminar registo", role: .destructive) { if let id = deleting?.id { store.mutate { $0.foods.removeAll { $0.id == id } } }; deleting = nil }.accessibilityIdentifier("food-delete-confirm")
                Button("Cancelar", role: .cancel) { deleting = nil }
            }
    }
}

private struct FoodForm: View {
    @EnvironmentObject private var store: GymStore
    @Environment(\.dismiss) private var dismiss
    @State var date: Date
    @State private var name = ""
    @State private var calories = ""
    private var valid: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.count <= 200 && Int(calories).map { (0...20000).contains($0) } == true }
    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Dia", selection: $date, displayedComponents: .date)
                TextField("Alimento ou refeição", text: $name).accessibilityIdentifier("food-name")
                TextField("Calorias (kcal)", text: $calories).keyboardType(.numberPad).accessibilityIdentifier("food-calories")
                Text("Introduz as calorias da porção consumida, por exemplo as indicadas no rótulo.").font(.caption).foregroundStyle(.secondary)
            }.navigationTitle("Novo registo").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Guardar") {
                            guard let value = Int(calories) else { return }
                            let id = UUID()
                            store.mutate { $0.foods.append(FoodEntry(id: id, date: date, name: name.trimmingCharacters(in: .whitespacesAndNewlines), calories: value)) }
                            if store.data.foods.contains(where: { $0.id == id }) { dismiss() }
                        }.disabled(!valid).accessibilityIdentifier("food-save")
                    }
                }
        }.tint(GymStyle.lime).preferredColorScheme(.dark)
    }
}

private func decimalInput(_ input: String) -> Double? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard text.range(of: "^[0-9]+([.,][0-9]+)?$", options: .regularExpression) != nil else { return nil }
    guard let value = Double(text.replacingOccurrences(of: ",", with: ".")), value.isFinite else { return nil }
    return value
}
