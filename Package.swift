// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "UnpackDock",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "UnpackDock", targets: ["UnpackDock"])],
    targets: [
        .target(name: "LibraryKit"),
        .executableTarget(name: "UnpackDock", dependencies: ["LibraryKit"]),
        .testTarget(name: "LibraryKitTests", dependencies: ["LibraryKit"])
    ]
)
