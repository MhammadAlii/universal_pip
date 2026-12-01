// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "universal_pip",
    platforms: [
        .macOS("11.0")
    ],
    products: [
        .library(name: "universal-pip", targets: ["universal_pip"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(name: "flutter_webrtc", path: "../flutter_webrtc")
    ],
    targets: [
        .target(
            name: "universal_pip",
            dependencies: [
                .product(name: "WebRTC", package: "flutter_webrtc"),
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("Resources/PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
