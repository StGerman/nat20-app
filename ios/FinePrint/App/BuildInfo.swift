import Foundation

/// Which build is on the phone: the semver from project.yml, and the build number, commit and time
/// that its Stamp build phase writes into Info.plist (CLAUDE.md, versions).
struct BuildInfo {
    let version: String
    let build: String
    /// Seven characters of the commit, "+" after it when the build had uncommitted changes.
    let commit: String
    let built: Date?

    static let current = BuildInfo(info: Bundle.main.infoDictionary ?? [:])

    init(info: [String: Any]) {
        version = info["CFBundleShortVersionString"] as? String ?? "?"
        build = info["CFBundleVersion"] as? String ?? "?"
        commit = info["FinePrintCommit"] as? String ?? "?"
        built = (info["FinePrintBuilt"] as? String).flatMap { try? Date($0, strategy: .iso8601) }
    }

    /// "0.1.0 (412)", as Settings shows it.
    var short: String { "\(version) (\(build))" }

    /// The build time in the phone's own zone, or "?" when the build was not stamped.
    var builtText: String {
        built?.formatted(date: .abbreviated, time: .shortened) ?? "?"
    }
}
