import SwiftUI

struct PhoneView: View {
    @ObservedObject var link: ProbeLink
    @AppStorage("probe.phoneSets") private var sets = 0
    @Environment(\.scenePhase) private var scenePhase

    private var variant: String { Bundle.main.object(forInfoDictionaryKey: "ProbeVariant") as? String ?? "—" }

    var body: some View {
        NavigationStack {
            List {
                Section("Primeiro teste: iPhone") {
                    LabeledContent("Variante", value: variant)
                    LabeledContent("Versão", value: "\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"))")
                    LabeledContent("Séries locais", value: String(sets))
                    Button("Registar série local") { sets += 1 }
                    Text("Feche e reabra a aplicação para verificar que o contador permanece guardado neste iPhone.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Ligação ao Apple Watch") {
                    LabeledContent("Sessão de comunicação", value: link.activated ? "Ativa" : "Inativa")
                    LabeledContent("Relógio emparelhado", value: link.paired ? "Sim" : "Não")
                    LabeledContent("Aplicação no relógio", value: link.installed ? "Instalada" : "Não detetada")
                    LabeledContent("Contacto imediato", value: link.reachable ? "Disponível" : "Indisponível")
                    #if HAS_WATCH_COMPANION
                    Button("Enviar mensagem ao Watch") { link.sendPing() }.disabled(!link.activated)
                    #else
                    Text("Esta variante contém apenas a aplicação iPhone. A variante watch acrescenta a aplicação do relógio.")
                        .font(.footnote).foregroundStyle(.secondary)
                    #endif
                    Text(link.notice).font(.footnote)
                    if let ping = link.lastPing {
                        Text(ping.message)
                        Text(ping.sentAt, style: .time).font(.caption).foregroundStyle(.secondary)
                    }
                }
                if let packet = link.workout {
                    Section("Últimos dados do treino no Watch") {
                        LabeledContent("Estado", value: packet.message)
                        LabeledContent("Séries no relógio", value: String(packet.completedSets ?? 0))
                        if let rate = packet.heartRate {
                            LabeledContent("Última amostra", value: "\(rate.formatted(.number.precision(.fractionLength(0)))) bpm")
                        } else { Text("Ainda sem amostras cardíacas.") }
                        if let measuredAt = packet.measuredAt {
                            LabeledContent("Hora da amostra", value: measuredAt.formatted(date: .omitted, time: .standard))
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                Text("Idade da amostra: \(max(0, Int(context.date.timeIntervalSince(measuredAt)))) s")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Text("Dados do sensor do Apple Watch. O valor apresentado é a última amostra recebida, que pode estar desatualizada.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section("Privacidade") {
                    Text("O contador e o último estado recebido ficam neste dispositivo. Não são enviados para um servidor. Na variante health, concluir um treino no relógio guarda-o na aplicação Saúde.")
                        .font(.footnote)
                }
            }
            .navigationTitle("GymApp Prova")
            .onChange(of: scenePhase) { phase in if phase == .active { link.refresh() } }
        }
    }
}
