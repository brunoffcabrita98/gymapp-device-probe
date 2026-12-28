import SwiftUI

@main
struct GymProbeWatchApp: App {
    @StateObject private var link = ProbeLink.shared
    var body: some Scene {
        WindowGroup { WatchView(link: link) }
    }
}
