// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "logitech-switcher",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "LogiCore"),
        .target(name: "LogiHID", dependencies: ["LogiCore"]),
        .target(name: "LogiAgent", dependencies: ["LogiCore", "LogiHID"]),
        .executableTarget(name: "logitech-switcher", dependencies: ["LogiAgent", "LogiCore", "LogiHID"]),
        .executableTarget(name: "logitech-switcher-menu", dependencies: ["LogiAgent", "LogiCore"]),
        .executableTarget(name: "spike", dependencies: ["LogiCore"]),
        .testTarget(name: "LogiCoreTests", dependencies: ["LogiCore"], exclude: ["Fixtures"]),
        .testTarget(name: "LogiAgentTests", dependencies: ["LogiAgent", "LogiCore", "LogiHID"]),
    ]
)
