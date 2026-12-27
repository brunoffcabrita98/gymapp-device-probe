// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GymProbeCore",
    platforms: [.macOS(.v13)],
    products: [.library(name: "GymProbeCore", targets: ["GymProbeCore"])],
    targets: [
        .target(
            name: "GymProbeCore",
            path: "Native",
            exclude: [
                "Shared/ProbeLink.swift", "Watch", "UITests",
                "iPhone/GymProbeApp.swift", "iPhone/GymUI.swift", "iPhone/HistoryView.swift",
                "iPhone/PhoneView.swift", "iPhone/ProfileView.swift"
            ],
            sources: ["Shared/ProbePacket.swift", "Shared/GymModels.swift", "Shared/EditableSetInput.swift", "iPhone/GymStore.swift"]
        ),
        .testTarget(name: "GymProbeCoreTests", dependencies: ["GymProbeCore"], path: "Tests/GymProbeCoreTests")
    ]
)
