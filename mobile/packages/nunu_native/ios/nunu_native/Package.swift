// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "nunu_native",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "nunu-native", targets: ["nunu_native"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(name: "flutter_webrtc", path: "../flutter_webrtc")
    ],
    targets: [
        .target(
            name: "nunu_native",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "flutter-webrtc", package: "flutter_webrtc"),
                .product(name: "WebRTC", package: "flutter_webrtc")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy"),
                .copy("Sounds")
            ],
            linkerSettings: [
                .linkedFramework("SoundAnalysis"),
                .linkedFramework("AVFoundation")
            ]
        )
    ]
)
