import Foundation
import Relay
import Synchronization
import TableLink

/// A table reached by its key from any network, and its agents, which think here (nat20-table decisions
/// 0140 and 0142). The seat, the pictures and the agents share one line, kept up between `start` and
/// `rest`. The agents' model calls come out at `calls()`, where the app's `RelayClient` makes them with
/// the player's own sign-in: no token goes in, and no call crosses the network to the table.
public final class PhoneLine: Sendable {
    /// Why the agents left this phone for good.
    public enum Left: Sendable {
        /// Another device runs them now.
        case replaced
        /// The table's agents need a newer app.
        case outdated
    }

    /// What a picture's request was answered with: a status of 0 when no answer came.
    public struct Picture: Sendable {
        public let status: Int
        public let etag: String?
        public let data: Data
    }

    /// The library's table: every call on it may come from any thread.
    private struct Table: @unchecked Sendable {
        let table: AppTable
    }

    private struct Asked: @unchecked Sendable {
        let asking: Asking
    }

    /// Where the agents are kept, so they go on after the system took the app away. Only the library
    /// writes there, and no token; the system may clear it.
    private static let keep = URL.cachesDirectory.appending(path: "table-agents", directoryHint: .isDirectory)

    private let line: Table

    /// Nil for a link with no way from another network, or with one that is no address.
    public init?(link: TableLink, onLeft: @escaping @Sendable (Left) -> Void) {
        guard let away = link.away, let table = link.table, let port = UInt16(exactly: link.port) else { return nil }
        let parts = LinkParts(
            peer: away.peer.intoRustString(), via: away.via.intoRustString(), pass: away.pass.intoRustString(),
            host: link.host.intoRustString(), port: port, table: table.intoRustString(),
            seat: link.seatToken.intoRustString(), agents: (link.relayToken ?? "").intoRustString(),
            keep: Self.keep.path(percentEncoded: false).intoRustString())
        let leaving = Ear(onEnd: { onLeft($0 == RelayWire.closeReplaced ? .replaced : .outdated) })
        guard let made = app_table(parts, leaving) else { return nil }
        line = Table(table: made)
    }

    /// The app is in front: the line is dialled and kept up, and the agents think.
    public func start() {
        line.table.start()
    }

    /// The app leaves the screen: the line is let go, and the agents wait where they were.
    public func rest() {
        line.table.rest()
    }

    /// Why the last dial did not reach the table's server, in English for the developer's screen; nil
    /// when it did.
    public var trouble: String? {
        let said = line.table.trouble().toString()
        return said.isEmpty ? nil : said
    }

    /// The seat's wire, for a `SeatClient`.
    public func seat() -> RelaySocket {
        LineSocket { line.table.seat($0) }
    }

    /// The agents' model calls, for a `RelayClient`.
    public func calls() -> RelaySocket {
        LineSocket { line.table.calls($0) }
    }

    /// Asks for a picture the table's data named; `etag` is the one an older copy came with.
    public func picture(_ path: String, etag: String?) async -> Picture {
        guard let path = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return .none }
        let answer = OneAnswer()
        let asked = Asked(
            asking: line.table.picture(
                path.intoRustString(), (etag ?? "").intoRustString(), Basket(onCome: { answer.give($0) })))
        return await withTaskCancellationHandler {
            let picture = await answer.wait()
            return withExtendedLifetime(asked) { picture }
        } onCancel: {
            // The request ends when `asked` goes, and then nobody answers.
            answer.give(.none)
        }
    }
}

extension PhoneLine.Picture {
    static let none = PhoneLine.Picture(status: 0, etag: nil, data: Data())
}

/// One picture, given once and waited for once, in either order.
final class OneAnswer: Sendable {
    private struct State {
        var given: PhoneLine.Picture?
        var waiting: CheckedContinuation<PhoneLine.Picture, Never>?
    }

    private let state = Mutex(State())

    func give(_ picture: PhoneLine.Picture) {
        let waiting = state.withLock { state -> CheckedContinuation<PhoneLine.Picture, Never>? in
            guard state.given == nil else { return nil }
            state.given = picture
            defer { state.waiting = nil }
            return state.waiting
        }
        waiting?.resume(returning: picture)
    }

    func wait() async -> PhoneLine.Picture {
        await withCheckedContinuation { waiting in
            let given = state.withLock { state -> PhoneLine.Picture? in
                if state.given == nil { state.waiting = waiting }
                return state.given
            }
            if let given { waiting.resume(returning: given) }
        }
    }
}
