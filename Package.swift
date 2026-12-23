// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AnyColour",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "AnyColourCore", targets: ["AnyColourCore"]),
        .library(name: "AnyColourCanvas", targets: ["AnyColourCanvas"]),
        .library(name: "AnyColourUI", targets: ["AnyColourUI"]),
    ],
    targets: [
        .target(name: "AnyColourCore"),
        .target(name: "AnyColourCanvas", dependencies: ["AnyColourCore"]),
        .target(name: "AnyColourUI", dependencies: ["AnyColourCore", "AnyColourCanvas"]),
        .executableTarget(name: "AnyColour", dependencies: ["AnyColourUI"]),
        .executableTarget(name: "anycolour-bench", dependencies: ["AnyColourCore", "AnyColourCanvas"]),
        .testTarget(name: "AnyColourCoreTests", dependencies: ["AnyColourCore"]),
        .testTarget(name: "AnyColourCanvasTests", dependencies: ["AnyColourCore", "AnyColourCanvas"]),
        .testTarget(name: "AnyColourAppTests", dependencies: ["AnyColourCore", "AnyColourUI"]),
    ]
)
