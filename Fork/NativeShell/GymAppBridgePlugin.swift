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
        CAPPluginMethod(name: "openProfile", returnType: CAPPluginReturnPromise)
    ]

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
    @StateObject private var link = ProbeLink()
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
