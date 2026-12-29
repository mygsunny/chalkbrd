// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ProviderKit",
    platforms: [.macOS(.v26)],
    products: [.library(name: "ProviderKit", targets: ["ProviderKit"])],
    targets: [
        .target(name: "ProviderKit"),
        .testTarget(name: "ProviderKitTests", dependencies: ["ProviderKit"], resources: [.copy("Fixtures")]),
    ],
    swiftLanguageModes: [.v6]
)
