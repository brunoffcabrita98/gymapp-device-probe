import SwiftUI

@main
struct GymProbeWatchApp: App {
    @StateObject private var link = ProbeLink()
    var body: some Scene {
        WindowGroup { WatchView(link: link) }
    }
}
