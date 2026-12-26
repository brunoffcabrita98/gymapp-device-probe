import Combine
import Foundation
import WatchConnectivity

final class ProbeLink: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var activated = false
    @Published private(set) var reachable = false
    @Published private(set) var paired = false
    @Published private(set) var installed = false
    @Published private(set) var lastPing: ProbePacket?
    @Published private(set) var workout: ProbePacket?
    @Published private(set) var receivedAt: Date?
    @Published private(set) var notice = "A preparar ligação."

    private let store: UserDefaults
    private var link: WCSession?
    private static let workoutKey = "probe.latestWorkout.v1"

    init(store: UserDefaults = .standard) {
        self.store = store
        super.init()
        if let data = store.data(forKey: Self.workoutKey),
           let saved = try? JSONDecoder().decode(ProbePacket.self, from: data), saved.isValid {
            workout = saved
        }
        guard WCSession.isSupported() else { notice = "WatchConnectivity indisponível."; return }
        link = WCSession.default
        link?.delegate = self
        link?.activate()
    }

    func refresh() {
        guard let link else { return }
        activated = link.activationState == .activated
        reachable = link.isReachable
        #if os(iOS)
        paired = link.isPaired
        installed = link.isWatchAppInstalled
        #else
        installed = link.isCompanionAppInstalled
        #endif
    }

    func sendPing() {
        #if os(watchOS)
        let origin = "Apple Watch"
        #else
        let origin = "iPhone"
        #endif
        send(ProbePacket(kind: "ping", message: "Mensagem de diagnóstico enviada pelo \(origin)."), durable: true)
    }

    func send(_ packet: ProbePacket, durable: Bool = false) {
        guard packet.isValid, let data = try? JSONEncoder().encode(packet) else { return }
        guard let link, link.activationState == .activated else {
            notice = "Ligação ainda inativa. Volte a enviar com ambas as aplicações abertas."
            return
        }
        let payload: [String: Any] = ["packet": data]
        do { try link.updateApplicationContext(payload) }
        catch { notice = "Contexto pendente: \(error.localizedDescription)" }
        if durable { link.transferUserInfo(payload) }
        if link.isReachable {
            link.sendMessage(payload, replyHandler: { _ in
                DispatchQueue.main.async { self.notice = "Receção confirmada pelo outro dispositivo." }
            }, errorHandler: { _ in
                DispatchQueue.main.async { self.notice = "Entrega imediata indisponível; contexto aguarda sincronização." }
            })
        } else {
            notice = "Outro dispositivo indisponível agora; entrega em segundo plano depende do sistema."
        }
    }

    private func receive(_ payload: [String: Any]) {
        guard let data = payload["packet"] as? Data, data.count < 8192,
              let packet = try? JSONDecoder().decode(ProbePacket.self, from: data), packet.isValid else { return }
        DispatchQueue.main.async {
            if packet.kind == "workout" {
                guard packet.supersedes(self.workout) else { return }
                self.workout = packet
                self.store.set(data, forKey: Self.workoutKey)
            } else {
                guard packet.supersedes(self.lastPing) else { return }
                self.lastPing = packet
            }
            self.receivedAt = Date()
            self.notice = "Dados recebidos."
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            self.refresh()
            self.notice = error.map { "Falha de ligação: \($0.localizedDescription)" } ?? "Ligação ativada."
        }
        receive(session.receivedApplicationContext)
    }

    func sessionReachabilityDidChange(_ session: WCSession) { DispatchQueue.main.async { self.refresh() } }
    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) { receive(applicationContext) }
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) { receive(userInfo) }
    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        receive(message)
        replyHandler(["received": true])
    }
    #if os(iOS)
    func sessionWatchStateDidChange(_ session: WCSession) { DispatchQueue.main.async { self.refresh() } }
    func sessionDidBecomeInactive(_ session: WCSession) { DispatchQueue.main.async { self.refresh() } }
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    #endif
}
