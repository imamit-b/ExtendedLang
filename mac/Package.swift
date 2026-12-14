// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ExtendedLang",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "ExtendedLang",
            path: "Sources/ExtendedLang",
            linkerSettings: [
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("AppKit"),
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
