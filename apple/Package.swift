// swift-tools-version: 5.9
import PackageDescription

/// Linux/macOS unit tests for the widget snapshot model. The iPhone app itself is generated
/// with XcodeGen (`project.yml`); this package only compiles the shared Foundation sources.
let package = Package(
    name: "OverloadWidgetSnapshot",
    platforms: [.macOS(.v13), .iOS(.v17)],
    products: [
        .library(name: "OverloadShared", targets: ["OverloadShared"]),
    ],
    targets: [
        .target(
            name: "OverloadShared",
            path: "Shared",
            exclude: [
                "Resources",
                "PrivacyInfo.xcprivacy",
                "ExerciseLibrary.swift",
                "ProGate.swift",
            ]
        ),
        .testTarget(
            name: "OverloadSharedTests",
            dependencies: ["OverloadShared"],
            path: "Tests"
        ),
    ]
)
