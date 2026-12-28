import Foundation
import SignIn

/// What a UI test sets at launch (picture-book system design §4.4), in a debug build only: a release
/// build reads none of it. Each is a launch argument followed by its value.
enum Hooks {
    /// Every secret in memory, none in the Keychain, so a test starts clean and leaves nothing.
    static var testing: Bool { has("-uitest") }
    /// Starts signed in, with no real account.
    static var signedIn: Bool { has("-uitest-signed-in") }
    /// The last table, as if the player had sat at it before.
    static var lastTable: String? { value("-uitest-last") }
    /// What the scanner reads, one button per payload, separated by `|` (the simulator has no camera).
    static var scans: [String]? { value("-uitest-scan")?.split(separator: "|").map(String.init) }
    /// The camera's permission: `denied` or `authorized`.
    static var camera: String? { value("-uitest-camera") }

    /// What stands a moment to be read stands until a finger ends it, so that a slow machine sees it too.
    static var momentsHold: Bool { has("-uitest-hold") }

    /// The store secrets live in: the Keychain, or memory under a UI test.
    static func store() -> SecretStore {
        #if DEBUG
            if testing {
                var values: [SecretKey: String] = [:]
                if signedIn { values[.refresh] = "uitest" }
                if let lastTable { values[.lastTable] = lastTable }
                return MemoryStore(values)
            }
        #endif
        return KeychainStore()
    }

    private static func has(_ flag: String) -> Bool {
        #if DEBUG
            return ProcessInfo.processInfo.arguments.contains(flag)
        #else
            return false
        #endif
    }

    private static func value(_ flag: String) -> String? {
        #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            guard let at = arguments.firstIndex(of: flag), at + 1 < arguments.count else { return nil }
            return arguments[at + 1]
        #else
            return nil
        #endif
    }
}
