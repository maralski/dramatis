// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "dramatis",
    platforms: [.macOS(.v14)],
    dependencies: [.package(url: "https://github.com/maralski/ming-tts.git", from: "0.2.3")],
    targets: [
        .target(name: "DramatisKit"),
        .target(name: "DramatisStage", dependencies: ["DramatisKit", .product(name: "MingTTS", package: "ming-tts")]),
        .executableTarget(name: "dramatis", dependencies: ["DramatisKit", "DramatisStage"]),
        .executableTarget(name: "DramatisMenu", dependencies: ["DramatisKit", "DramatisStage"]),
        .testTarget(name: "DramatisKitTests", dependencies: ["DramatisKit"]),
    ]
)
