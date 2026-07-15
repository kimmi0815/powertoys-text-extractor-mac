// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "TextExtractor",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "TextExtractor", targets: ["TextExtractorApp"])
    ],
    targets: [
        .target(
            name: "TextExtractorCore",
            path: "Sources/TextExtractorCore",
            linkerSettings: [
                .linkedFramework("CoreText"),
                .linkedFramework("Vision")
            ]
        ),
        .executableTarget(
            name: "TextExtractorApp",
            dependencies: ["TextExtractorCore"],
            path: "Sources/TextExtractorApp",
            swiftSettings: [
                .define("TEXT_EXTRACTOR_INTERNAL_TESTING", .when(configuration: .debug))
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreText"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("Vision")
            ]
        ),
        .executableTarget(
            name: "TextExtractorCoreChecks",
            dependencies: ["TextExtractorCore"],
            path: "Tests/TextExtractorCoreChecks"
        )
    ],
    swiftLanguageVersions: [.v5]
)
