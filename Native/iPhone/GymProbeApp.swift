import SwiftUI

@main
struct GymProbeApp: App {
    @StateObject private var link = ProbeLink()
    var body: some Scene {
        WindowGroup { PhoneView(link: link) }
    }
}
