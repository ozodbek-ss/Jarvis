// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Shisha",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Shisha",
            path: "Sources/Shisha",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("CoreWLAN"),
                .linkedFramework("IOKit"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("ServiceManagement"),
            ]
        )
    ]
)
