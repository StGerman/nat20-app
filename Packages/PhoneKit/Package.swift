// swift-tools-version: 6.2
// The table reached from any network and its agents, thinking on this device (nat20-table CON-98): the
// library nat20-table releases, its Swift glue, and what the app sees of the two. Apart from TableKit,
// whose tests then need no download.
import PackageDescription

let package = Package(
    name: "PhoneKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "PhoneLine", targets: ["PhoneLine"])],
    dependencies: [.package(path: "../TableKit")],
    targets: [
        // Both lines are written by ci/pull-phone.sh.
        .binaryTarget(
            name: "Nat20PhoneFFI",
            url: "https://github.com/StGerman/nat20-table/releases/download/phone-75d325f42376/Nat20Phone.xcframework.zip",
            checksum: "8470daf871ba8b6d4c27bbe0b23d0b0bc6d0305c6e28bed78cfc83d3aa5a2f79"),
        .target(
            name: "PhoneLine",
            dependencies: [
                "Nat20PhoneFFI",
                .product(name: "Relay", package: "TableKit"),
                .product(name: "TableLink", package: "TableKit"),
            ],
            // The licences of the crates in the library, from the same release.
            resources: [.copy("Resources/licences.txt")],
            linkerSettings: [
                .linkedFramework("Network"), .linkedFramework("Security"), .linkedFramework("SystemConfiguration"),
                .linkedLibrary("resolv"),
            ]),
        .testTarget(name: "PhoneLineTests", dependencies: ["PhoneLine"]),
    ]
)
