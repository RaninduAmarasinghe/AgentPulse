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
            dependencies: ["AgentPulse"],
            swiftSettings: [
                .unsafeFlags([
                    "-F",
                    "/Library/Developer/CommandLineTools/Library/Developer/Frameworks"
                ])
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-F",
                    "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                    "-Xlinker",
                    "-rpath",
                    "-Xlinker",
                    "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                    "-framework",
                    "Testing",
                    "-Xlinker",
                    "-rpath",
                    "-Xlinker",
                    "/Library/Developer/CommandLineTools/Library/Developer/usr/lib"
                ])
            ]
        ),
    ]
)
