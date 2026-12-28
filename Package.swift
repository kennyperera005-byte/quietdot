// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "Quietdot",
    platforms: [.macOS("26.0")],
    products: [
        .library(name: "HeadphoneKit", targets: ["HeadphoneKit"]),
        .library(name: "HeadphoneShared", targets: ["HeadphoneShared"])
    ],
    dependencies: [
        // GPL-3.0, copied from 1.17.0 with small local changes. See Vendor/CHANGES.md.
        .package(path: "Vendor/swift-nothing-ear")
    ],
    targets: [
        .target(
            name: "HeadphoneKit",
            dependencies: ["HeadphoneShared", .product(name: "SwiftNothingEar", package: "swift-nothing-ear")]
        ),
        .target(name: "HeadphoneShared"),
        .executableTarget(name: "HeadphoneTest", dependencies: ["HeadphoneKit"]),
        .testTarget(name: "QuietdotTests", dependencies: ["HeadphoneShared", "HeadphoneKit"])
    ],
    swiftLanguageModes: [.v5]
)
