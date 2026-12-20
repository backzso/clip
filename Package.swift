// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Clip",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Clip", targets: ["ClipApp"])],
    targets: [
        .target(name: "ClipCore", linkerSettings: [.linkedLibrary("sqlite3")]),
        .executableTarget(name: "ClipApp", dependencies: ["ClipCore"]),
        .testTarget(name: "ClipCoreTests", dependencies: ["ClipCore"]),
        .testTarget(name: "ClipAppTests", dependencies: ["ClipApp", "ClipCore"]),
    ]
)
