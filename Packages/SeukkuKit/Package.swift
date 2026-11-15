// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SeukkuKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "SeukkuKit", targets: ["SeukkuKit"]),
    ],
    targets: [
        .target(name: "SeukkuKit"),
        .testTarget(name: "SeukkuKitTests", dependencies: ["SeukkuKit"]),
    ]
)
