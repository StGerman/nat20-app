// swift-tools-version: 6.2
// The client's logic, apart from its views (docs/system-design.md §5.1): `swift test` runs it on the
// Mac in seconds, and the iPhone app and the Mac app (CON-39) both link it.
import PackageDescription

let package = Package(
    name: "TableKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SignIn", targets: ["SignIn"]),
        .library(name: "TableLink", targets: ["TableLink"]),
        .library(name: "Relay", targets: ["Relay"]),
        .library(name: "Seat", targets: ["Seat"]),
        .library(name: "Screen", targets: ["Screen"]),
    ],
    targets: [
        .target(name: "SignIn"),
        .target(name: "TableLink"),
        .target(name: "Relay"),
        .target(name: "Seat", dependencies: ["Relay"]),
        // The page's reducer ported (system design §5.3): pure, it imports Foundation and Seat only.
        .target(name: "Screen", dependencies: ["Seat"]),
        .testTarget(name: "SignInTests", dependencies: ["SignIn"]),
        .testTarget(name: "TableLinkTests", dependencies: ["TableLink"]),
        .testTarget(name: "RelayTests", dependencies: ["Relay"]),
        // Reads the tapes in Tests/Goldens/ (ci/pull-goldens.sh) by path, so no target copies 6 MB.
        .testTarget(name: "SeatTests", dependencies: ["Seat", "Relay"]),
        .testTarget(name: "ScreenTests", dependencies: ["Screen", "Seat"]),
    ]
)
