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
            url: "https://github.com/StGerman/nat20-table/releases/download/phone-e00ba7739f45/Nat20Phone.xcframework.zip",
            checksum: "b382b677b4fe7a8a97219233c17aa371996c2486db9ee44b94c24ffcfb06ffe1"),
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
