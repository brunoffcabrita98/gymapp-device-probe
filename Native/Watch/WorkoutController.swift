#if HEALTH_PROBE
import Combine
import Foundation
import HealthKit

final class WorkoutController: NSObject, ObservableObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    @Published private(set) var status = "Pronto para iniciar"
    @Published private(set) var active = false
    @Published private(set) var busy = false
    @Published private(set) var paused = false
    @Published private(set) var heartRate: Double?
    @Published private(set) var measuredAt: Date?
    @Published private(set) var sets = 0
    @Published private(set) var averageBpm: Double?
    @Published private(set) var maxBpm: Double?
    @Published private(set) var activeEnergyKcal: Double?

    private let health = HKHealthStore()
    private let link: ProbeLink
    private let heartType = HKQuantityType(.heartRate)
    private let energyType = HKQuantityType(.activeEnergyBurned)
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var sessionID = UUID().uuidString
    private var startedAt = Date()
    private var sequence: Int64 = 0
    private var saveOnEnd = false
    private var failed = false
    private var workoutID: String?
    private var pendingAssociation: ProbePacket?
    private var ledger = WatchCommandLedger()
    private var endedAt: Date?
    var elapsedSeconds: Double { builder?.elapsedTime(at: endedAt ?? Date()) ?? 0 }

    init(link: ProbeLink) {
        self.link = link
        super.init()
        if let bytes = UserDefaults.standard.data(forKey: "gym.watch.ledger"), let saved = try? JSONDecoder().decode(WatchCommandLedger.self, from: bytes) { ledger = saved }
        if let bytes = UserDefaults.standard.data(forKey: "gym.watch.association"), let saved = try? JSONDecoder().decode(ProbePacket.self, from: bytes), saved.isValid,
           Date().timeIntervalSince(saved.sentAt) < 86400, !ledger.closedSessions.contains(saved.sessionID ?? "") { pendingAssociation = saved }
        if let old = link.workout, ["starting", "running", "paused"].contains(old.state ?? ""), let id = old.sessionID {
            // A cached packet is not evidence that HealthKit recovered its old process.
            ledger.close(id)
            saveLedger()
            let stopped = ProbePacket(kind: "workout", message: "Sessão anterior interrompida", sessionID: id,
                                      sequence: (old.sequence ?? 0) < Int64.max ? (old.sequence ?? 0) + 1 : Int64.max, startedAt: old.startedAt, state: "failed",
                                      heartRate: old.heartRate, measuredAt: old.measuredAt, completedSets: old.completedSets,
                                      workoutID: old.workoutID, averageBpm: old.averageBpm, maxBpm: old.maxBpm,
                                      activeEnergyKcal: old.activeEnergyKcal, elapsedSeconds: old.elapsedSeconds)
            link.send(stopped, durable: true)
            status = "Sessão anterior interrompida. Inicia uma nova sessão."
        }
        link.commandHandler = { [weak self] in self?.handle($0) }
        if let command = link.latestCommand { handle(command) }
    }

    private func saveLedger() { if let bytes = try? JSONEncoder().encode(ledger) { UserDefaults.standard.set(bytes, forKey: "gym.watch.ledger") } }

    private func handle(_ command: ProbePacket) {
        guard !busy, ledger.accept(command, currentSessionID: active ? sessionID : nil, currentWorkoutID: active ? workoutID : nil) else {
            link.report(busy ? "Comando não aplicado: aguarda o fim da operação atual." : "Comando repetido, atrasado ou de outra sessão ignorado.")
            return
        }
        saveLedger()
        switch command.action {
        case "associate", "start":
            pendingAssociation = command
            if let bytes = try? JSONEncoder().encode(command) { UserDefaults.standard.set(bytes, forKey: "gym.watch.association") }
            workoutID = command.workoutID
            if !active { sessionID = command.sessionID! }
            if command.action == "start" { start() }
            else if active { publish(state: paused ? "paused" : "running", durable: true) }
            else { status = "Treino do iPhone associado. Toca em Iniciar sessão." }
        case "pause": if active && !paused { session?.pause() }
        case "resume": if active && paused { session?.resume() }
        case "finish": finish()
        case "discard": discard()
        default: break
        }
    }

    func start() {
        guard !active, !busy else { return }
        guard HKHealthStore.isHealthDataAvailable() else { status = "Saúde indisponível neste dispositivo"; return }
        if let pending = pendingAssociation, !ledger.closedSessions.contains(pending.sessionID ?? ""), Date().timeIntervalSince(pending.sentAt) < 86400 {
            sessionID = pending.sessionID!
            workoutID = pending.workoutID
        } else { sessionID = UUID().uuidString; workoutID = nil }
        startedAt = Date()
        sequence = 0
        sets = 0
        heartRate = nil
        averageBpm = nil
        maxBpm = nil
        activeEnergyKcal = nil
        measuredAt = nil
        endedAt = nil
        busy = true
        failed = false
        status = "A pedir autorização"
        let share: Set<HKSampleType> = [HKObjectType.workoutType(), energyType]
        let read: Set<HKObjectType> = [heartType, energyType]
        health.requestAuthorization(toShare: share, read: read) { success, error in
            DispatchQueue.main.async {
                guard success, self.health.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else {
                    self.busy = false
                    self.fail(error?.localizedDescription ?? "Sem autorização para guardar treinos")
                    return
                }
                self.beginAuthorized()
            }
        }
    }

    private func beginAuthorized() {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        do {
            let current = try HKWorkoutSession(healthStore: health, configuration: configuration)
            let collector = current.associatedWorkoutBuilder()
            let source = HKLiveWorkoutDataSource(healthStore: health, workoutConfiguration: configuration)
            for type in source.typesToCollect where type != heartType && type != energyType { source.disableCollection(for: type) }
            source.enableCollection(for: heartType, predicate: nil)
            source.enableCollection(for: energyType, predicate: nil)
            collector.dataSource = source
            current.delegate = self
            collector.delegate = self
            session = current
            builder = collector
            startedAt = Date()
            endedAt = nil
            sequence = 0
            sets = 0
            heartRate = nil
            measuredAt = nil
            averageBpm = nil
            maxBpm = nil
            activeEnergyKcal = nil
            paused = false
            failed = false
            saveOnEnd = false
            active = true
            status = "A iniciar sessão"
            publish(state: "starting")
            current.startActivity(with: startedAt)
            collector.beginCollection(withStart: startedAt) { success, error in
                DispatchQueue.main.async {
                    self.busy = false
                    if !success { self.fail(error?.localizedDescription ?? "Falha na recolha de dados") }
                }
            }
        } catch { busy = false; fail(error.localizedDescription) }
    }

    func recordSet() {
        guard active, !paused, !busy else { return }
        sets += 1
        publish(state: "running")
    }

    func togglePause() {
        guard active, !busy else { return }
        if paused { session?.resume() } else { session?.pause() }
    }

    func finish() { end(save: true) }
    func discard() { end(save: false) }

    private func end(save: Bool) {
        guard active, !busy else { return }
        busy = true
        ledger.close(sessionID)
        saveLedger()
        saveOnEnd = save
        status = save ? "A terminar e guardar" : "A descartar sessão"
        session?.end()
    }

    private func publish(state: String, durable: Bool = false) {
        guard sequence < Int64.max else { status = "Contador de sessão esgotado."; return }
        sequence += 1
        link.send(ProbePacket(kind: "workout", message: status, sessionID: sessionID,
            sequence: sequence, startedAt: startedAt, state: state, heartRate: heartRate,
            measuredAt: measuredAt, completedSets: sets, workoutID: workoutID,
            averageBpm: averageBpm, maxBpm: maxBpm, activeEnergyKcal: activeEnergyKcal,
            elapsedSeconds: elapsedSeconds), durable: durable)
    }

    private func fail(_ message: String) {
        guard !failed else { return }
        failed = true
        ledger.close(sessionID)
        saveLedger()
        saveOnEnd = false
        status = message
        publish(state: "failed", durable: true)
        session?.end()
        builder?.discardWorkout()
        session = nil
        builder = nil
        active = false
        busy = false
    }

    private func endCollection(at date: Date) {
        guard let collector = builder, !failed else { return }
        collector.endCollection(withEnd: date) { success, error in
            DispatchQueue.main.async {
                guard success else { self.fail(error?.localizedDescription ?? "Falha ao terminar recolha"); return }
                if self.saveOnEnd {
                    collector.finishWorkout { workout, error in
                        DispatchQueue.main.async {
                            if let error { self.fail(error.localizedDescription); return }
                            guard workout != nil else { self.fail("Saúde não confirmou o treino"); return }
                            self.complete("Guardado na Saúde")
                        }
                    }
                } else {
                    collector.discardWorkout()
                    self.complete("Sessão descartada")
                }
            }
        }
    }

    private func complete(_ message: String) {
        status = message
        active = false
        busy = false
        paused = false
        publish(state: "ended", durable: true)
        session = nil
        builder = nil
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                        from fromState: HKWorkoutSessionState, date: Date) {
        DispatchQueue.main.async {
            guard self.session === workoutSession, !self.failed else { return }
            switch toState {
            case .running:
                self.paused = false
                self.status = "Sessão em curso"
                self.publish(state: "running")
            case .paused:
                self.paused = true
                self.status = "Sessão pausada"
                self.publish(state: "paused")
            case .ended: self.endedAt = date; self.endCollection(at: date)
            default: break
            }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            guard self.session === workoutSession else { return }
            self.fail(error.localizedDescription)
        }
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        DispatchQueue.main.async {
            guard self.builder === workoutBuilder, self.active, !self.failed else { return }
            let unit = HKUnit.count().unitDivided(by: .minute())
            if collectedTypes.contains(self.heartType), let statistics = workoutBuilder.statistics(for: self.heartType) {
                if let quantity = statistics.mostRecentQuantity(), let interval = statistics.mostRecentQuantityDateInterval() {
                    let bpm = quantity.doubleValue(for: unit)
                    if bpm.isFinite && bpm > 0 { self.heartRate = bpm; self.measuredAt = interval.end }
                }
                if let value = statistics.averageQuantity()?.doubleValue(for: unit), value.isFinite && value > 0 {
                    self.averageBpm = value
                    if self.measuredAt == nil { self.measuredAt = statistics.endDate }
                }
                if let value = statistics.maximumQuantity()?.doubleValue(for: unit), value.isFinite && value > 0 {
                    self.maxBpm = value
                    if self.measuredAt == nil { self.measuredAt = statistics.endDate }
                }
            }
            if collectedTypes.contains(self.energyType), let statistics = workoutBuilder.statistics(for: self.energyType),
               let value = statistics.sumQuantity()?.doubleValue(for: .kilocalorie()), value.isFinite && value >= 0 {
                self.activeEnergyKcal = value
                if self.measuredAt == nil { self.measuredAt = statistics.endDate }
            }
            self.publish(state: self.paused ? "paused" : "running")
        }
    }
}
#endif
