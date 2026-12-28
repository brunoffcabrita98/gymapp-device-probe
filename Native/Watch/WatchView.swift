import SwiftUI

struct WatchView: View {
    @ObservedObject var link: ProbeLink
    @Environment(\.scenePhase) private var scenePhase
    #if HEALTH_PROBE
    @StateObject private var workout: WorkoutController
    #endif

    init(link: ProbeLink) {
        self.link = link
        #if HEALTH_PROBE
        _workout = StateObject(wrappedValue: WorkoutController(link: link))
        #endif
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Text(link.reachable ? "iPhone disponível" : "iPhone sem contacto imediato")
                        .font(.caption).foregroundStyle(.secondary)
                    #if HEALTH_PROBE
                    Divider()
                    Image(systemName: "heart.fill").font(.largeTitle).foregroundStyle(.green)
                    Text(workout.status).font(.headline)
                    if let rate = workout.heartRate {
                        Text("\(rate.formatted(.number.precision(.fractionLength(0)))) bpm")
                            .font(.title2.monospacedDigit())
                        if let date = workout.measuredAt {
                            Text(date, style: .time).font(.caption2).foregroundStyle(.secondary)
                        }
                    } else { Text("Sem amostras cardíacas").font(.caption) }
                    if workout.active {
                        TimelineView(.periodic(from: .now, by: 1)) { _ in
                            Text("\(Int(workout.elapsedSeconds) / 60) min · \(Int(workout.elapsedSeconds) % 60) s").monospacedDigit()
                        }
                        if let average = workout.averageBpm { Text("Média: \(Int(average)) bpm").font(.caption) }
                        if let maximum = workout.maxBpm { Text("Máximo: \(Int(maximum)) bpm").font(.caption) }
                        if let energy = workout.activeEnergyKcal { Text("\(energy.formatted(.number.precision(.fractionLength(0)))) kcal ativas").font(.caption) }
                        Text("Séries no Watch: \(workout.sets)")
                        Button("Registar série") { workout.recordSet() }.disabled(workout.paused || workout.busy)
                        Button(workout.paused ? "Retomar" : "Pausar") { workout.togglePause() }.disabled(workout.busy)
                        Button("Terminar e guardar") { workout.finish() }.tint(.orange).disabled(workout.busy)
                        Button("Descartar sessão", role: .destructive) { workout.discard() }.disabled(workout.busy)
                    } else {
                        Button("Iniciar sessão") { workout.start() }.disabled(workout.busy)
                        Text("Inicia também o teu plano no iPhone. Esta sessão recolhe o pulso; terminar e guardar acrescenta o treino à Saúde.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    #else
                    Text("Variante de comunicação. Sem recolha de dados de saúde.")
                        .font(.caption).foregroundStyle(.secondary)
                    #endif
                    Text(link.notice).font(.caption2).foregroundStyle(.secondary)
                }.padding(.horizontal, 4)
            }
            .navigationTitle("GymApp")
            .onChange(of: scenePhase) { phase in if phase == .active { link.refresh() } }
        }
    }
}
