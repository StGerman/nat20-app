// swift-tools-version: 6.2
// The client's logic, apart from its views (docs/system-design.md §5.1): `swift test` runs it on the
// Mac in seconds, and the iPhone app and the Mac app (CON-39) both link it.
import PackageDescription

let package = Package(
    name: "TableKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SignIn", targets: ["SignIn"]),
        .library(name: "Cloud", targets: ["Cloud"]),
        .library(name: "TableLink", targets: ["TableLink"]),
        .library(name: "Relay", targets: ["Relay"]),
        .library(name: "Seat", targets: ["Seat"]),
        .library(name: "Screen", targets: ["Screen"]),
        .library(name: "Scenery", targets: ["Scenery"]),
        .library(name: "Stories", targets: ["Stories"]),
        .library(name: "ArtCache", targets: ["ArtCache"]),
        .library(name: "TableUI", targets: ["TableUI"]),
        .library(name: "Launcher", targets: ["Launcher"]),
        .library(name: "TableMenu", targets: ["TableMenu"]),
    ],
    targets: [
        .target(name: "SignIn"),
        // The lobby's client on the generated types (nat20-table decisions 0139 and 0141): the account, its stories
        // and heroes, and a table for each; and the name server that finds it. It imports Foundation, Network and SignIn only.
        .target(name: "Cloud", dependencies: ["SignIn"], exclude: ["LOBBY_SOURCE"]),
        .target(name: "TableLink"),
        .target(name: "Relay"),
        .target(name: "Seat", dependencies: ["Relay"]),
        // The page's reducer ported (system design §5.3): pure, it imports Foundation and Seat only.
        .target(name: "Screen", dependencies: ["Seat"]),
        // A place as a model, drawn by our own small Metal renderer (docs/who-is-where-design.md §7). Its shaders are
        // compiled in CI (ci/build-shaders.sh) and lie in Shaders/, so Xcode never needs the Metal Toolchain.
        .target(
            name: "Scenery", dependencies: ["Screen", "Seat"], exclude: ["Scenery.metal"],
            resources: [.copy("Shaders"), .copy("Land")]),
        // The stories the phone sat at (nat20-table docs/design/your-stories-design.md §4): the list on disk, their links in the Keychain.
        .target(name: "Stories", dependencies: ["ArtCache", "Screen", "Seat", "SignIn", "TableLink"]),
        // The table's pictures, fetched with the seat token in a header and cached (system design §7).
        .target(name: "ArtCache"),
        // The views of a Screen (system design §3): never the socket, the relay or the sign-in.
        .target(
            name: "TableUI", dependencies: ["Screen", "Seat", "Scenery", "ArtCache"],
            resources: [.process("Resources/Theme.xcassets"), .copy("Resources/Fonts"), .copy("Resources/Marks-LICENSE.txt")]),
        // The Mac's table launcher (nat20-table decision 0148, docs/table-launcher-design.md): its state, the
        // steps behind a Shell, the /admin client on the generated types, and Claude's tools.
        .target(name: "Launcher", dependencies: ["Seat"], exclude: ["ADMIN_SOURCE"]),
        // The launcher's window in the Mac's menu bar, the code, the tools' listener (design §3, §5.1); macOS only.
        .target(name: "TableMenu", dependencies: ["Launcher", "TableLink", "TableUI"]),
        .testTarget(name: "SignInTests", dependencies: ["SignIn"]),
        .testTarget(name: "CloudTests", dependencies: ["Cloud", "SignIn"]),
        .testTarget(name: "TableLinkTests", dependencies: ["TableLink"]),
        .testTarget(name: "RelayTests", dependencies: ["Relay"]),
        // Reads the tapes in Tests/Goldens/ (ci/pull-goldens.sh) by path, so no target copies 6 MB.
        .testTarget(name: "SeatTests", dependencies: ["Seat", "Relay"]),
        .testTarget(name: "ScreenTests", dependencies: ["Screen", "Seat"]),
        .testTarget(name: "SceneryTests", dependencies: ["Scenery", "Screen", "Seat"]),
        .testTarget(name: "StoriesTests", dependencies: ["Stories", "ArtCache", "Screen", "Seat", "SignIn", "TableLink"]),
        .testTarget(name: "ArtCacheTests", dependencies: ["ArtCache"]),
        .testTarget(name: "TableUITests", dependencies: ["TableUI", "Screen", "Seat"]),
        .testTarget(name: "LauncherTests", dependencies: ["Launcher", "Seat"]),
        .testTarget(name: "TableMenuTests", dependencies: ["TableMenu", "Launcher"]),
    ]
)
