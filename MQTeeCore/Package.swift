// swift-tools-version: 6.2

// Rust MQTT core for the app: the XCFramework built by rust/build-xcframework.sh (not committed)
// and the UniFFI Swift bindings generated next to it. A package of its own so the generated
// bindings compile with nonisolated default isolation, apart from the app's MainActor default.

import PackageDescription

let package = Package(
    name: "MQTeeCore",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [
        .library(name: "MQTeeCore", targets: ["MQTeeCore"])
    ],
    targets: [
        .binaryTarget(name: "mqtee_coreFFI", path: "mqtee_core.xcframework"),
        .target(name: "MQTeeCore", dependencies: ["mqtee_coreFFI"])
    ]
)
