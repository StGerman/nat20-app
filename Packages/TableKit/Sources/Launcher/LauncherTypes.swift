import Foundation

/// What a line of the menu, or `open_table`, opens (design §3.2).
public enum Choice: Equatable, Sendable {
    /// A visit to the arrivals book, in its language.
    case arrivals(Admin.Language)
    /// An adventure by its folder, with a made hero at the human's seat or the pack's own (nil), in
    /// the table's language (nat20-table CON-82).
    case adventure(String, hero: String?, language: Admin.Language = .en)

    /// The `/admin` request for it: a phone's seat, the model's clerk.
    var source: Admin.TableSource {
        switch self {
        case .arrivals(let language): .arrivals(.init(language: language))
        // English is the table's own: left out, so a checkout from before CON-82 still opens it.
        case .adventure(let id, let hero, let language):
            .adventure(.init(adventure: id, hero: hero, language: language == .en ? nil : language))
        }
    }
}

/// The four steps of an opening (design §3.3, rule 1).
public enum Step: String, Equatable, Sendable, CaseIterable {
    case pulling, building, starting, opening
}

/// Where the launcher is: what the menu draws and `table_status` says.
public enum LauncherState: Equatable, Sendable {
    /// No table from the menu.
    case idle
    /// Opening `choice`: the step in hand and the last line it printed.
    case opening(Step, Choice, line: String?)
    /// The menu's table and its link.
    case open(Admin.TableOpened)
    /// An opening that failed, and the lines that say why.
    case failed(LauncherFailure)
}

/// The launcher at one moment, for the menu: read at once, so a question never pairs one table's
/// state with another's generation.
public struct LauncherSnapshot: Equatable, Sendable {
    public let state: LauncherState
    /// `Launcher.generation`: which of the menu's tables `state` is about.
    public let generation: Int
    /// Whether Claude's tools opened the menu's table.
    public let askedByClaude: Bool
    /// Whether the menu's table is kept and its game has not ended, shown or behind an opening.
    public let gameGoesOn: Bool
}

/// What the person allowed beyond the usual (design §4 rules 3 and 4, §5.1).
public struct Consent: Equatable, Sendable {
    /// Stop a game in play: a `playing` table, seated now or not.
    public var stopGame: Bool
    /// Stop a server the menu did not start, or its own holding tables the menu did not open, with every
    /// table it holds.
    public var stopOutsideServer: Bool
    /// The menu's table `stopGame` was given for, as `Launcher.generation` counted it when asked; nil
    /// for whichever table is the menu's now (Claude's tools ask at the moment they act).
    public var generation: Int?

    public init(stopGame: Bool = false, stopOutsideServer: Bool = false, generation: Int? = nil) {
        self.stopGame = stopGame
        self.stopOutsideServer = stopOutsideServer
        self.generation = generation
    }
}

/// Why the launcher did not do what was asked, in words the menu and the tools show.
public enum LauncherFailure: Error, Equatable, Sendable {
    /// An opening is going already.
    case busy
    /// A game is in play at this table; stopping it needs `stopGame` for `generation`, the table refused.
    case inPlay(title: String, generation: Int)
    /// A server the menu did not start must be stopped for the new build; it holds these tables.
    case outsideServer(tables: [Admin.TableInfo])
    /// The menu's own server must be restarted for the new build, and holds these tables the menu did
    /// not open (`nat20 new` in Terminal reaches it too).
    case otherTables(tables: [Admin.TableInfo])
    /// A `git` step failed.
    case git(String)
    /// The build failed: cargo's last lines.
    case build(log: [String])
    /// The server did not start, or `/admin` did not answer in time: the log's last lines.
    case serverDidNotStart(log: [String])
    /// A server being restarted did not stop when asked; it keeps running, and its process id.
    case serverWillNotStop(pid: Int32)
    /// The table server refused, in its own words.
    case refused(Admin.AdminError)
    /// No table from the menu is open.
    case noTable
    /// The opening was cancelled.
    case cancelled
    /// A program the steps need is not on this Mac's login `PATH`.
    case notFound(String)
    /// The table server stopped answering.
    case unreachable

    /// What any error of a step means to the menu.
    static func of(_ error: any Error, cancelled: Bool) -> LauncherFailure {
        switch error {
        case let failure as LauncherFailure: failure
        case ShellFailure.notFound(let name): .notFound(name)
        case AdminFailure.refused(let refusal): .refused(refusal)
        case is AdminFailure: .unreachable
        default: cancelled ? .cancelled : .serverDidNotStart(log: ["\(error)"])
        }
    }

    /// One plain line for the menu and the tools.
    public var words: String {
        switch self {
        case .busy: "A table is opening already."
        case .inPlay(let title, _): "\(title) is in play. Stopping it ends the game."
        case .outsideServer(let tables): Self.outside(tables)
        case .otherTables(let tables): Self.others(tables, then: "start the new build")
        case .git(let step): "git \(step) failed."
        case .build: "The build failed. No table was opened."
        case .serverDidNotStart: "The table did not start."
        case .serverWillNotStop(let pid): "The old table server (process \(pid)) did not stop. No table was opened."
        case .refused(let refusal): refusal.message
        case .noTable: "No table is open from the menu."
        case .cancelled: "The opening was cancelled."
        case .notFound(let name): "\(name) was not found on this Mac."
        case .unreachable: "The table server does not answer."
        }
    }

    /// The lines under the words: cargo's or the server's.
    public var log: [String] {
        switch self {
        case .build(let log), .serverDidNotStart(let log): log
        default: []
        }
    }

    /// The words for tables the menu did not open on its own server, before `then`.
    public static func others(_ tables: [Admin.TableInfo], then: String) -> String {
        let more = tables.count == 1 ? "1 more table" : "\(tables.count) more tables"
        let playing = tables.filter { $0.state == .playing }.map(\.title)
        let inPlay = playing.isEmpty ? "" : ", \(playing.count) in play: \(playing.joined(separator: ", "))"
        let them = tables.count == 1 ? "it" : "them"
        return "The server holds \(more), opened outside the menu\(inPlay). Stop \(them) too and \(then)?"
    }

    /// The words for every table the menu's own server holds, before `then` (moving the checkout).
    public static func held(_ tables: [Admin.TableInfo], then: String) -> String {
        let held = tables.count == 1 ? "1 table" : "\(tables.count) tables"
        let playing = tables.filter { $0.state == .playing }.map(\.title)
        let inPlay = playing.isEmpty ? "" : ", \(playing.count) in play: \(playing.joined(separator: ", "))"
        return "The table server holds \(held)\(inPlay). Stop it and \(then)?"
    }

    private static func outside(_ tables: [Admin.TableInfo]) -> String {
        let playing = tables.filter { $0.state == .playing }.map(\.title)
        let held = tables.count == 1 ? "1 table" : "\(tables.count) tables"
        let inPlay = playing.isEmpty ? "" : ", \(playing.count) in play: \(playing.joined(separator: ", "))"
        return "A server started outside the menu holds \(held)\(inPlay). Stop them all and start the new build?"
    }
}

/// Where the launcher works.
public struct LauncherSettings: Sendable {
    /// The nat20-table checkout.
    public var checkout: URL
    /// The server's log, `~/Library/Logs/Fine Print Table/server.log`.
    public var log: URL
    /// Where the server says its port and token.
    public var home: ServerHome
    /// How long a starting server has to answer `/admin`.
    public var startWait: Duration
    /// How often a starting or stopping server is looked at.
    public var poll: Duration
    /// Where the lists last read are kept, for when no server runs (design §5).
    public var remembered: URL?

    public init(
        checkout: URL, log: URL, home: ServerHome = .standard, remembered: URL? = nil, startWait: Duration = .seconds(20)
    ) {
        self.checkout = checkout
        self.log = log
        self.home = home
        self.remembered = remembered
        self.startWait = startWait
        poll = .milliseconds(250)
    }

    /// `target/release/nat20` in the checkout.
    var binary: URL { checkout.appendingPathComponent("target/release/nat20") }
}
