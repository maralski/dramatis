// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "dramatis",
    platforms: [.macOS(.v14)],
    dependencies: [.package(url: "https://github.com/maralski/ming-tts.git", from: "0.2.2")],
    targets: [
        .target(name: "DramatisKit"),
        .executableTarget(name: "dramatis", dependencies: ["DramatisKit", .product(name: "MingTTS", package: "ming-tts")]),
        .testTarget(name: "DramatisKitTests", dependencies: ["DramatisKit"]),
    ]
)
