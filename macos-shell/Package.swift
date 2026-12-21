// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "JarvisShell",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "JarvisShell",
            path: "Sources/JarvisShell",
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
