// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KuiSheMusic",
    platforms: [
        .macOS("14.2")
    ],
    products: [
        .executable(name: "KuiSheMusic", targets: ["KuiSheMusic"])
    ],
    targets: [
        .target(
            name: "ViperDSP",
            path: "Sources/ViperDSP",
            publicHeadersPath: "include",
            cxxSettings: [
                .unsafeFlags(["-O3", "-std=c++17"])
            ],
            linkerSettings: [
                .linkedFramework("Accelerate")
            ]
        ),
        .executableTarget(
            name: "KuiSheMusic",
            dependencies: ["ViperDSP"],
            path: "Sources/KuiSheMusic",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Accelerate"),
                .linkedFramework("CoreMotion"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ],
    cxxLanguageStandard: .cxx17
)
