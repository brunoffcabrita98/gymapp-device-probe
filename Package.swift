// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GymProbeCore",
    products: [.library(name: "GymProbeCore", targets: ["GymProbeCore"])],
    targets: [
        .target(name: "GymProbeCore", path: "Native/Shared", exclude: ["ProbeLink.swift"], sources: ["ProbePacket.swift", "GymModels.swift"]),
        .testTarget(name: "GymProbeCoreTests", dependencies: ["GymProbeCore"], path: "Tests/GymProbeCoreTests")
    ]
)
