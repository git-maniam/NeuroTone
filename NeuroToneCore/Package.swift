// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "NeuroToneCore",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "NeuroToneCore", targets: ["NeuroToneCore"]),
        .executable(name: "render-masters", targets: ["render-masters"]),
        .executable(name: "verify-masters", targets: ["verify-masters"]),
        .executable(name: "import-recording", targets: ["import-recording"]),
        .executable(name: "make-voice-chants", targets: ["make-voice-chants"]),
    ],
    targets: [
        .target(name: "NeuroToneCore", resources: [.process("Resources")]),
        .executableTarget(name: "render-masters", dependencies: ["NeuroToneCore"], path: "Tools/render-masters"),
        .executableTarget(name: "verify-masters", dependencies: ["NeuroToneCore"], path: "Tools/verify-masters"),
        .executableTarget(name: "import-recording", dependencies: ["NeuroToneCore"], path: "Tools/import-recording"),
        .executableTarget(name: "make-voice-chants", dependencies: ["NeuroToneCore"], path: "Tools/make-voice-chants"),
        .testTarget(name: "NeuroToneCoreTests", dependencies: ["NeuroToneCore"]),
    ]
)
