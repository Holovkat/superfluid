// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SuperfluidMenuBar",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "SuperfluidMenuBarCore", targets: ["SuperfluidMenuBarCore"]),
        .executable(name: "SuperfluidMenuBar", targets: ["SuperfluidMenuBar"])
    ],
    targets: [
        .target(
            name: "SuperfluidMenuBarCore",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .executableTarget(
            name: "SuperfluidMenuBar",
            dependencies: ["SuperfluidMenuBarCore"]
        ),
        .testTarget(
            name: "SuperfluidMenuBarTests",
            dependencies: ["SuperfluidMenuBarCore"]
        )
    ]
)
