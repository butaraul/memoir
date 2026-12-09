// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Memoir",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Memoir",
            path: "Sources/Memoir",
            linkerSettings: [.linkedLibrary("sqlite3")]
        )
    ],
    swiftLanguageModes: [.v6]
)
