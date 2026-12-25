// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AroumaCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "AroumaCore", targets: ["AroumaCore"])],
    targets: [
        .target(name: "AroumaCore"),
        .testTarget(name: "AroumaCoreTests", dependencies: ["AroumaCore"], resources: [.copy("Files")]),
    ]
)
