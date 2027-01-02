import Foundation

/// How fast the last table answered, for the developer's screen: what a game away from home is measured
/// by (nat20-table CON-102). Only the last time of each kind is kept, and nothing of the table.
struct LineTimes {
    /// What was waited for; the raw value is its key in `UserDefaults`.
    enum Wait: String, CaseIterable {
        /// From sitting down to the table's `hello`.
        case satDown = "line.satDown"
        /// From the app being in front again to the same.
        case cameBack = "line.cameBack"
        /// From a drop in front, a network change say, to the same.
        case reconnected = "line.reconnected"
        /// A picture's request to its last byte; only one large enough to be a drawn page.
        case picture = "line.picture"
    }

    private static let drawnPage = 100_000
    private static let troubleKey = "line.trouble"
    private static let lobbyKey = "line.lobby"

    private var waiting: (wait: Wait, since: ContinuousClock.Instant)?
    private var resting = true
    private var met = false

    /// The app is in front. It says so again after a glance at the notifications, which let nothing go.
    mutating func front() {
        guard resting else { return }
        resting = false
        waiting = (wait: met ? Wait.cameBack : .satDown, since: ContinuousClock.now)
    }

    mutating func rest() {
        resting = true
        waiting = nil
    }

    mutating func dropped() {
        guard !resting, waiting == nil else { return }
        waiting = (wait: .reconnected, since: ContinuousClock.now)
    }

    mutating func online() {
        guard let waiting else { return }
        self.waiting = nil
        met = true
        Self.keep(waiting.wait, ContinuousClock.now - waiting.since)
    }

    static func picture(_ bytes: Int, _ took: Duration) {
        guard bytes >= drawnPage else { return }
        keep(.picture, took, "\(bytes / 1000) KB in ")
    }

    /// Why a dial did not reach the table, and when. It stays after a later one did, so a game that failed
    /// away from home can be read about at home.
    static func trouble(_ why: String) { keep(why, troubleKey) }

    /// Why the lobby's answer did not come, and when.
    static func lobbyTrouble(_ why: String) { keep(why, lobbyKey) }

    private static func keep(_ why: String, _ key: String) {
        let at = Date.now.formatted(date: .abbreviated, time: .standard)
        UserDefaults.standard.set("\(at): \(why)", forKey: key)
    }

    static var lastTrouble: String {
        UserDefaults.standard.string(forKey: troubleKey) ?? "none yet"
    }

    static var lastLobbyTrouble: String {
        UserDefaults.standard.string(forKey: lobbyKey) ?? "none yet"
    }

    /// What the screen shows: "0.84 s, 26 Dec 2026 at 23:41:07".
    static func last(_ wait: Wait) -> String {
        UserDefaults.standard.string(forKey: wait.rawValue) ?? "none yet"
    }

    private static func keep(_ wait: Wait, _ took: Duration, _ what: String = "") {
        let seconds = took.formatted(.units(allowed: [.seconds], width: .narrow, fractionalPart: .show(length: 2)))
        let at = Date.now.formatted(date: .abbreviated, time: .standard)
        UserDefaults.standard.set("\(what)\(seconds), \(at)", forKey: wait.rawValue)
    }
}
