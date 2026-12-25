// swift-tools-version: 6.0
// Only for the tests of the app's logic (`swift test` on a Mac or on Linux). The app itself is built from project.yml.
import PackageDescription

let package = Package(
    name: "AroumaApp",
    platforms: [.iOS(.v17), .macOS(.v14)],
    dependencies: [.package(path: "../Core")],
    targets: [
        .target(name: "AppModel", dependencies: [.product(name: "AroumaCore", package: "Core")], path: "Sources/Model", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "AppModelTests", dependencies: ["AppModel"], path: "Tests", swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
