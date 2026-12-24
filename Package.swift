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
        // AVKit is named because nothing but SwiftUI's VideoPlayer uses it: the linker would drop it, and the
        // player then crashes when it cannot find AVPlayerView.
        .target(
            name: "AnyColourUI", dependencies: ["AnyColourCore", "AnyColourCanvas"],
            resources: [.process("Resources")], swiftSettings: strict,
            linkerSettings: [.linkedFramework("AVKit")]),
        // Not named "AnyColour": Xcode would confuse it with the iPad app target built from the same file.
        .executableTarget(
            name: "AnyColourMac", dependencies: ["AnyColourUI"], path: "Sources/AnyColour", swiftSettings: strict),
        .executableTarget(
            name: "anycolour-bench", dependencies: ["AnyColourCore", "AnyColourCanvas", "AnyColourUI"],
            swiftSettings: strict),
        // Makes up input for everything that reads bytes from outside; `make fuzz` runs it for as long as wanted.
        .target(
            name: "AnyColourFuzzing", dependencies: ["AnyColourCore", "AnyColourCanvas", "AnyColourUI"],
            swiftSettings: strict),
        .executableTarget(name: "anycolour-fuzz", dependencies: ["AnyColourFuzzing"], swiftSettings: strict),
        .testTarget(name: "AnyColourFuzzTests", dependencies: ["AnyColourFuzzing"], swiftSettings: strict),
        .testTarget(name: "AnyColourCoreTests", dependencies: ["AnyColourCore"], swiftSettings: strict),
        .testTarget(
            name: "AnyColourCanvasTests", dependencies: ["AnyColourCore", "AnyColourCanvas"], swiftSettings: strict),
        .testTarget(
            name: "AnyColourAppTests", dependencies: ["AnyColourCore", "AnyColourUI"], swiftSettings: strict),
    ]
)
