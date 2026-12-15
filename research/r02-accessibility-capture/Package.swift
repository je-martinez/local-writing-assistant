// swift-tools-version: 6.2
import PackageDescription

// No third-party dependencies: only the Swift toolchain and the macOS SDK (ApplicationServices, AppKit).
let package = Package(
    name: "r02-accessibility-capture",
    platforms: [.macOS("27.0")],
    targets: [
        .target(name: "CaptureCore"),
        .executableTarget(name: "r02-probe", dependencies: ["CaptureCore"]),
        .testTarget(name: "CaptureCoreTests", dependencies: ["CaptureCore"]),
    ]
)
