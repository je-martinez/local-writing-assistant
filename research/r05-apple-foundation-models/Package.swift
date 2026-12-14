// swift-tools-version: 6.2
import PackageDescription

// No third-party dependencies: only the Swift toolchain and the macOS SDK (FoundationModels).
let package = Package(
    name: "r05-apple-foundation-models",
    platforms: [.macOS("27.0")],
    targets: [
        .target(name: "SidecarCore"),
        .executableTarget(name: "fm-sidecar", dependencies: ["SidecarCore"]),
        .testTarget(name: "SidecarCoreTests", dependencies: ["SidecarCore"]),
    ]
)
