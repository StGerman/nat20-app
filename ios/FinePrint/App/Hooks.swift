import ArtCache
import Cloud
import Foundation
import SignIn
import Stories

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

    /// A folder that holds the table's pictures, by their art paths: a UI test's table serves none.
    static var art: ArtCache.Carry? {
        guard let folder = value("-uitest-art") else { return nil }
        return { path, _ in
            let file = try? Data(contentsOf: URL(filePath: folder).appending(path: path))
            return file.map { .init(status: 200, etag: nil, data: $0) } ?? .init(status: 404, etag: nil, data: Data())
        }
    }

    /// How many seconds a story on its way is waited for: a slow simulator must not run out of them.
    static var wait: Duration? { value("-uitest-wait").flatMap(Int.init).map { .seconds($0) } }

    /// What stands a moment to be read, the die and the signature, stands on (`momentsHold`).
    static var momentsHold: Bool { has("-uitest-hold") }

    /// The models a sign-in offers, by `slug`, separated by `|`: a UI test never asks the real list.
    static func models() -> ModelList? {
        guard testing else { return nil }
        let offered = value("-uitest-models")?.split(separator: "|").map { ChatModel(id: String($0), name: String($0)) }
        let file = URL.temporaryDirectory.appending(path: "models-\(UUID().uuidString).json")
        return ModelList(file: file) {
            guard let offered else { throw SignInError.notSignedIn }
            return offered
        }
    }

    /// The lobby: a UI test names its own on this machine, or plays with none.
    static func lobby() -> LobbyClient? {
        let address = testing ? value("-uitest-lobby").flatMap(URL.init(string:)) : LobbyClient.address
        return address.map { LobbyClient($0, trouble: LineTimes.lobbyTrouble) }
    }

    /// The token endpoint: a UI test names its own on this machine. With one a sign-in shows no sheet.
    static func tokens() -> TokenClient {
        tokenEndpoint.map { TokenClient(endpoint: $0) } ?? TokenClient()
    }

    /// What the sheet would have brought, in a UI test with a token endpoint of its own.
    static func callback(to pending: PendingSignIn) -> [String: String]? {
        tokenEndpoint == nil ? nil : ["state": pending.state, "code": "uitest", "client_id": "uitest"]
    }

    private static var tokenEndpoint: URL? { testing ? value("-uitest-tokens").flatMap(URL.init(string:)) : nil }

    /// Where the stories are kept: the app's own folder, or an empty one of its own under a UI test.
    static func stories() -> StoryFolder {
        if testing { return StoryFolder(URL.temporaryDirectory.appending(path: "stories-\(UUID().uuidString)")) }
        return StoryFolder(URL.applicationSupportDirectory.appending(path: "stories", directoryHint: .isDirectory))
    }

    /// The store secrets live in: the Keychain, or memory under a UI test.
    static func store() -> SecretStore {
        #if DEBUG
            if testing {
                var values: [SecretKey: String] = [:]
                if signedIn { values[.refresh] = "uitest" }
                if value("-uitest-lobby") != nil { values[.account] = "uitest" }
                if tokenEndpoint != nil { (values[.clientId], values[.player]) = ("uitest", "ann") }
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
