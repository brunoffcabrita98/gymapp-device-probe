import SwiftUI

struct ConnectionView: View {
    @ObservedObject var link: ProbeLink
    @Environment(\.scenePhase) private var phase
    var body: some View {
        List {
            Section("Apple Watch") {
                LabeledContent("Relógio emparelhado", value: link.paired ? "Sim" : "Não")
                LabeledContent("Aplicação no relógio", value: link.installed ? "Instalada" : "Não detetada")
                LabeledContent("Contacto imediato", value: link.reachable ? "Disponível" : "Indisponível")
                Text("Este IPA inclui a aplicação do Apple Watch. A sua instalação depende da assinatura e do método de instalação. A ativação da comunicação no iPhone não confirma a instalação no relógio.").font(.footnote).foregroundStyle(.secondary)
                Button("Atualizar estado") { link.refresh() }
                Button("Verificar comunicação") { link.sendPing() }.disabled(!link.activated || !link.installed)
                Text(link.notice).font(.caption).foregroundStyle(.secondary)
            }
            Section("Treino e Saúde") {
                Text("Quando a aplicação estiver instalada no Watch, abre GymApp no relógio e inicia uma sessão. O relógio pede acesso à Saúde para recolher o pulso e guardar o treino quando escolheres terminar e guardar.")
                Text("Nesta versão, a sessão de sensor é iniciada e terminada no relógio. O plano e as cargas são registados no iPhone. Os dois registos ainda não são associados automaticamente; o histórico do iPhone não usa um selo de treino validado.").font(.footnote).foregroundStyle(.secondary)
            }
            if let packet = link.workout {
                Section("Últimos dados recebidos") {
                    LabeledContent("Estado", value: packet.message)
                    LabeledContent("Séries no relógio", value: String(packet.completedSets ?? 0))
                    if let rate = packet.heartRate { LabeledContent("Último pulso", value: "\(shortNumber(rate)) bpm") }
                    if let measuredAt = packet.measuredAt {
                        LabeledContent("Amostra", value: measuredAt.formatted(date: .abbreviated, time: .standard))
                        TimelineView(.periodic(from: .now, by: 1)) { context in Text("Idade da amostra: \(max(0, Int(context.date.timeIntervalSince(measuredAt)))) s").font(.caption).foregroundStyle(.secondary) }
                    }
                    Text("A última amostra pode estar desatualizada. Não são calculadas calorias ou médias cardíacas a partir de uma leitura isolada.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section("Privacidade") {
                Text("Planos, séries, medições e alimentos são guardados no iPhone. A exportação só partilha o ficheiro que escolheres guardar. Os dados cardíacos são recolhidos pelo Watch mediante autorização; os treinos guardados na Saúde seguem as tuas definições Apple de sincronização.").font(.footnote)
            }
        }.navigationTitle("Watch e Saúde").navigationBarTitleDisplayMode(.inline)
            .onAppear { link.refresh() }.onChange(of: phase) { value in if value == .active { link.refresh() } }
    }
}
