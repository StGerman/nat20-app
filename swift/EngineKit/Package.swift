// swift-tools-version: 6.0
// The engine for Swift: a thin wrapper over the engine-ffi staticlib (brief §4, §7 step 1).
// Build the library first: `cargo build --release -p engine-ffi` at the repo root.
import PackageDescription

let library = Context.packageDirectory + "/../../target/release"

let package = Package(
    name: "EngineKit",
    platforms: [.macOS(.v15)],
    products: [.library(name: "EngineKit", targets: ["EngineKit"])],
    targets: [
        .systemLibrary(name: "CNat20Engine", path: "Sources/CNat20Engine"),
        .target(
            name: "EngineKit",
            dependencies: ["CNat20Engine"],
            linkerSettings: [.unsafeFlags(["-L", library])]
        ),
        .testTarget(name: "EngineKitTests", dependencies: ["EngineKit"]),
    ]
)
