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

    private let health = HKHealthStore()
    private let link: ProbeLink
    private let heartType = HKQuantityType(.heartRate)
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var sessionID = UUID().uuidString
    private var startedAt = Date()
    private var sequence = 0
    private var saveOnEnd = false
    private var failed = false

    init(link: ProbeLink) { self.link = link; super.init() }

    func start() {
        guard !active, !busy else { return }
        guard HKHealthStore.isHealthDataAvailable() else { status = "Saúde indisponível neste dispositivo"; return }
        busy = true
        status = "A pedir autorização"
        let share: Set<HKSampleType> = [HKObjectType.workoutType()]
        let read: Set<HKObjectType> = [heartType]
        health.requestAuthorization(toShare: share, read: read) { success, error in
            DispatchQueue.main.async {
                guard success, self.health.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else {
                    self.busy = false
                    self.status = error?.localizedDescription ?? "Sem autorização para guardar treinos"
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
            for type in source.typesToCollect where type != heartType { source.disableCollection(for: type) }
            source.enableCollection(for: heartType, predicate: nil)
            collector.dataSource = source
            current.delegate = self
            collector.delegate = self
            session = current
            builder = collector
            sessionID = UUID().uuidString
            startedAt = Date()
            sequence = 0
            sets = 0
            heartRate = nil
            measuredAt = nil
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
        } catch { busy = false; status = error.localizedDescription }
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
        saveOnEnd = save
        status = save ? "A terminar e guardar" : "A descartar sessão"
        session?.end()
    }

    private func publish(state: String, durable: Bool = false) {
        sequence += 1
        link.send(ProbePacket(kind: "workout", message: status, sessionID: sessionID,
            sequence: sequence, startedAt: startedAt, state: state, heartRate: heartRate,
            measuredAt: measuredAt, completedSets: sets), durable: durable)
    }

    private func fail(_ message: String) {
        guard !failed else { return }
        failed = true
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
            case .ended: self.endCollection(at: date)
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
        guard collectedTypes.contains(heartType),
              let statistics = workoutBuilder.statistics(for: heartType),
              let quantity = statistics.mostRecentQuantity(),
              let interval = statistics.mostRecentQuantityDateInterval() else { return }
        let bpm = quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        DispatchQueue.main.async {
            guard self.builder === workoutBuilder, self.active, !self.failed, bpm.isFinite, bpm > 0 else { return }
            self.heartRate = bpm
            self.measuredAt = interval.end
            self.publish(state: self.paused ? "paused" : "running")
        }
    }
}
#endif
