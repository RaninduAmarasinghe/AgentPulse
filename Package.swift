// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "AgentPulse",

    platforms: [
        .macOS(.v13)
    ],

    targets: [
        .executableTarget(
            name: "AgentPulse"
        ),

        .testTarget(
            name: "AgentPulseTests",
            dependencies: ["AgentPulse"]
        ),
    ]
)
