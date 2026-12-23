// swift-tools-version: 6.2
import PackageDescription

/// Applied to every target: the compiler is the first linter.
let strict: [SwiftSetting] = [
    .treatAllWarnings(as: .error),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("InferIsolatedConformances"),
]

let package = Package(
    name: "AnyColour",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "AnyColourCore", targets: ["AnyColourCore"]),
        .library(name: "AnyColourCanvas", targets: ["AnyColourCanvas"]),
        .library(name: "AnyColourUI", targets: ["AnyColourUI"]),
    ],
    targets: [
        .target(name: "AnyColourCore", swiftSettings: strict),
        .target(name: "AnyColourCanvas", dependencies: ["AnyColourCore"], swiftSettings: strict),
        .target(name: "AnyColourUI", dependencies: ["AnyColourCore", "AnyColourCanvas"], swiftSettings: strict),
        .executableTarget(name: "AnyColour", dependencies: ["AnyColourUI"], swiftSettings: strict),
        .executableTarget(
            name: "anycolour-bench", dependencies: ["AnyColourCore", "AnyColourCanvas"], swiftSettings: strict),
        .testTarget(name: "AnyColourCoreTests", dependencies: ["AnyColourCore"], swiftSettings: strict),
        .testTarget(
            name: "AnyColourCanvasTests", dependencies: ["AnyColourCore", "AnyColourCanvas"], swiftSettings: strict),
        .testTarget(
            name: "AnyColourAppTests", dependencies: ["AnyColourCore", "AnyColourUI"], swiftSettings: strict),
    ]
)
