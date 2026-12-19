import Foundation

/// Where `nat20 serve` says its port, admin token and process id: `~/.nat20/server.json`, or
/// `$NAT20_HOME/server.json` (nat20-table `home.rs`), readable only by the user.
public struct ServerHome: Sendable {
    /// The folder, `~/.nat20` unless `NAT20_HOME` names another.
    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// The folder the table itself reads, from this process's environment.
    public static var standard: ServerHome {
        if let home = ProcessInfo.processInfo.environment["NAT20_HOME"], !home.isEmpty {
            return ServerHome(folder: URL(fileURLWithPath: home, isDirectory: true))
        }
        let user = FileManager.default.homeDirectoryForCurrentUser
        return ServerHome(folder: user.appendingPathComponent(".nat20", isDirectory: true))
    }

    public var file: URL { folder.appendingPathComponent("server.json") }

    /// The running server's file; nil when there is none or it does not read.
    public func read() -> Admin.ServerFile? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Admin.ServerFile.self, from: data)
    }
}
