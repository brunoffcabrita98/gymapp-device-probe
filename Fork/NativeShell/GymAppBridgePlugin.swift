import Foundation
import Capacitor
import SwiftUI
import UIKit

@objc(NativeGymAppBridge)
public class NativeGymAppBridge: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "NativeGymAppBridge"
    public let jsName = "GymAppBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "readLegacy", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "openProfile", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "readProfile", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveProfile", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "readWatchState", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "sendWatchCommand", returnType: CAPPluginReturnPromise)
    ]

    @objc func readWatchState(_ call: CAPPluginCall) {
        DispatchQueue.main.async { call.resolve(ProbeLink.shared.snapshot()) }
    }

    @objc func sendWatchCommand(_ call: CAPPluginCall) {
        guard let action = call.getString("action"), let workoutID = call.getString("workoutID") else {
            call.reject("Falta a ação ou o identificador do treino."); return
        }
        let sessionID = call.getString("sessionID") ?? UUID().uuidString
        DispatchQueue.main.async { call.resolve(ProbeLink.shared.sendCommand(action: action, workoutID: workoutID, sessionID: sessionID)) }
    }

    @objc func readProfile(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            let store = GymStore()
            guard store.error == nil else { call.reject(store.error!); return }
            do { call.resolve(try Self.profileSnapshot(store.data)) }
            catch { call.reject(error.localizedDescription) }
        }
    }

    @objc func saveProfile(_ call: CAPPluginCall) {
        guard let profile = call.getObject("profile"), let measurements = call.getArray("measurements"), let foods = call.getArray("foods") else {
            call.reject("É necessário enviar perfil, medições e alimentação completos."); return
        }
        do {
            let bytes = try JSONSerialization.data(withJSONObject: ["profile": profile, "measurements": measurements, "foods": foods])
            guard bytes.count <= 25 * 1024 * 1024 else { call.reject("Os dados excedem 25 MB."); return }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .millisecondsSince1970
            let incoming = try decoder.decode(NativeProfilePayload.self, from: bytes)
            DispatchQueue.main.async {
                let store = GymStore()
                guard store.error == nil else { call.reject(store.error!); return }
                // GymStore validates the complete candidate and writes atomically, retaining training history.
                store.mutate { data in data.profile = incoming.profile; data.measurements = incoming.measurements; data.foods = incoming.foods }
                guard store.error == nil else { call.reject(store.error!); return }
                do { call.resolve(try Self.profileSnapshot(store.data)) }
                catch { call.reject(error.localizedDescription) }
            }
        } catch { call.reject("Dados de perfil inválidos: \(error.localizedDescription)") }
    }

    private static func profileSnapshot(_ data: GymData) throws -> [String: Any] {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        let payload = NativeProfilePayload(profile: data.profile, measurements: data.measurements, foods: data.foods)
        return try JSONSerialization.jsonObject(with: encoder.encode(payload)) as? [String: Any] ?? [:]
    }

    @objc func readLegacy(_ call: CAPPluginCall) {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("GymApp", isDirectory: true).appendingPathComponent("gym-data-v1.json")
        guard FileManager.default.fileExists(atPath: url.path) else {
            call.resolve(["exists": false]); return
        }
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= 25 * 1024 * 1024 else { call.reject("A cópia anterior excede 25 MB; o ficheiro permanece intacto."); return }
            let bytes = try Data(contentsOf: url)
            guard let raw = String(data: bytes, encoding: .utf8),
                  let state = try JSONSerialization.jsonObject(with: bytes) as? [String: Any] else {
                call.reject("O ficheiro anterior não é JSON válido e foi preservado."); return
            }
            _ = try JSONDecoder().decode(GymData.self, from: bytes).validated()
            let exercises = try JSONSerialization.jsonObject(with: JSONEncoder().encode(ExerciseCatalog.all))
            call.resolve(["exists": true, "raw": raw, "state": state, "exercises": exercises,
                          "dateEpoch": "2001-01-01T00:00:00Z"])
        } catch { call.reject("Não foi possível ler os dados anteriores: \(error.localizedDescription)") }
    }

    @objc func openProfile(_ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let self, let presenter = self.bridge?.viewController else { call.reject("Ecrã nativo indisponível."); return }
            guard presenter.presentedViewController == nil else { call.reject("Fecha o ecrã atual antes de abrir o perfil."); return }
            let view = NativeGymProfileContainer {
                presenter.dismiss(animated: true)
            }
            let controller = UIHostingController(rootView: view)
            controller.modalPresentationStyle = .fullScreen
            presenter.present(controller, animated: true) { call.resolve(["opened": true]) }
        }
    }
}

private struct NativeGymProfileContainer: View {
    @StateObject private var store = GymStore()
    @StateObject private var link = ProbeLink.shared
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Perfil GymApp").font(.headline)
                Spacer()
                Button("Fechar", action: close).fontWeight(.semibold).accessibilityIdentifier("native-profile-close")
            }.padding(.horizontal, 20).padding(.vertical, 12).background(GymStyle.background)
            ProfileView(link: link).environmentObject(store)
        }.tint(GymStyle.lime).preferredColorScheme(.dark)
            .alert("Dados locais", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                Button("OK") { store.error = nil }
            } message: { Text(store.error ?? "") }
    }
}

private struct NativeProfilePayload: Codable {
    let profile: UserProfile
    let measurements: [BodyMeasurement]
    let foods: [FoodEntry]
}
