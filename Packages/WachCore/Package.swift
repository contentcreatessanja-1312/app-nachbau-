// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "WachCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "WachCore", targets: ["WachCore"])
    ],
    targets: [
        .target(name: "WachCore"),
        .testTarget(name: "WachCoreTests", dependencies: ["WachCore"])
    ]
)
