import Foundation

/// Where a table is and the tokens to sit at it, from the link the table prints and copies
/// (`fineprint://table?host=…&port=…&token=…&relay=…`, nat20-table `listener.ts`). A server that holds
/// many tables (the Rust table, nat20-table CON-49) adds `table=<id>`, and each wire is then under
/// `/table/<id>/`; a link without it is today's one-table server.
///
/// The seat token opens the seat wire and fetches the art; the relay token, when there is one, opens
/// the relay wire only (docs/system-design.md §4.3). A link read from a QR code is the same link.
public struct TableLink: Equatable, Sendable {
    /// How a phone off the home network reaches the table's server (nat20-table decision 0142): by its key,
    /// through a relay. `pass` opens the relay and no table.
    public struct Away: Equatable, Sendable {
        public let peer: String
        public let via: String
        public let pass: String

        public init(peer: String, via: String, pass: String) {
            self.peer = peer
            self.via = via
            self.pass = pass
        }

        /// Nil unless all three are there and read as what they are: a key, an address, a word.
        init?(_ query: [String: String]) {
            guard let peer = query["peer"], peer.count == 64, peer.allSatisfy(\.isHexDigit),
                let via = query["via"], URL(string: via)?.host() != nil,
                let pass = query["pass"], !pass.isEmpty
            else { return nil }
            self.init(peer: peer, via: via, pass: pass)
        }
    }

    public let host: String
    public let port: Int
    public let seatToken: String
    public let relayToken: String?
    /// The table's id on a server that holds many; nil for a one-table server.
    public let table: String?
    /// Nil for a table that is played on the home network only.
    public let away: Away?

    public init(host: String, port: Int, seatToken: String, relayToken: String? = nil, table: String? = nil, away: Away? = nil) {
        self.host = host
        self.port = port
        self.seatToken = seatToken
        self.relayToken = relayToken
        self.table = table
        self.away = away
    }

    /// Reads a pasted, opened or scanned link, the Mac's short `code` too; nil when it is not a table's.
    public init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parts = URLComponents(string: Self.text(ofCode: trimmed) ?? trimmed), parts.scheme == "fineprint", parts.host == "table"
        else { return nil }
        var query: [String: String] = [:]
        for item in parts.queryItems ?? [] { query[item.name] = item.value ?? "" }
        guard let host = query["host"], Self.isHost(host),
            let portText = query["port"], let port = Int(portText), (1...65_535).contains(port),
            let token = query["token"], Self.isToken(token)
        else { return nil }
        let relay = query["relay"].flatMap { Self.isToken($0) ? $0 : nil }
        // A table id that is not one would send the phone to the wrong seat: the whole link is refused.
        let table = query["table"]
        if let table, !Self.isTableID(table) { return nil }
        self.init(host: host, port: port, seatToken: token, relayToken: relay, table: table, away: Away(query))
    }

    /// The seat wire, with the seat token: the one way the game comes in (picture-book system design §5.1).
    public var seatURL: URL {
        var parts = base(scheme: "ws")
        parts.path = table.map { "/table/\($0)/seat" } ?? "/"
        parts.queryItems = [URLQueryItem(name: "token", value: seatToken)]
        return parts.url ?? URL(fileURLWithPath: "/")
    }

    /// Where the table serves a picture its data named (`plates/…`, `portraits/…`); the seat token goes
    /// in a header, never in the address (system design §7).
    public func artURL(_ path: String) -> URL? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard !parts.isEmpty, parts.allSatisfy({ !$0.isEmpty && $0 != ".." && $0 != "." }) else { return nil }
        var url = base(scheme: "http")
        url.path = prefix + "/art/" + path
        return url.url
    }

    /// The Mac's name as the player knows it: the host without `.local` (spec L5).
    public var name: String {
        host.hasSuffix(".local") ? String(host.dropLast(".local".count)) : host
    }

    /// The relay wire, when the link carries a relay token.
    public var relayURL: URL? {
        guard let relayToken else { return nil }
        var parts = base(scheme: "ws")
        parts.path = prefix + "/relay"
        parts.queryItems = [URLQueryItem(name: "relay", value: relayToken)]
        return parts.url
    }

    /// The link again, for keeping between launches.
    public var text: String {
        var parts = URLComponents()
        parts.scheme = "fineprint"
        parts.host = "table"
        var items = [
            URLQueryItem(name: "host", value: host),
            URLQueryItem(name: "port", value: String(port)),
            URLQueryItem(name: "token", value: seatToken),
        ]
        if let relayToken { items.append(URLQueryItem(name: "relay", value: relayToken)) }
        if let table { items.append(URLQueryItem(name: "table", value: table)) }
        if let away {
            items += [("peer", away.peer), ("via", away.via), ("pass", away.pass)].map { URLQueryItem(name: $0, value: $1) }
        }
        parts.queryItems = items
        return parts.string ?? ""
    }

    /// Where this table's routes start: `/table/<id>` on a server of many tables, else the root.
    private var prefix: String {
        table.map { "/table/\($0)" } ?? ""
    }

    private func base(scheme: String) -> URLComponents {
        var parts = URLComponents()
        parts.scheme = scheme
        parts.host = host
        parts.port = port
        return parts
    }

    /// An IPv4 address or a host name: dot-separated labels of letters, digits and inner hyphens, so
    /// nothing can ride in it and a URL can always be made from it.
    private static func isHost(_ host: String) -> Bool {
        guard !host.isEmpty, host.count <= 253 else { return false }
        return host.split(separator: ".", omittingEmptySubsequences: false).allSatisfy { label in
            (1...63).contains(label.count) && label.first != "-" && label.last != "-"
                && label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
        }
    }

    /// A table's id: 1 to 32 lowercase letters, digits, `-` or `_`, so it is one path segment.
    private static func isTableID(_ id: String) -> Bool {
        (1...32).contains(id.count) && id.allSatisfy { $0.isASCII && ($0.isLowercase || $0.isNumber || $0 == "-" || $0 == "_") }
    }

    /// The table's tokens are hex.
    private static func isToken(_ token: String) -> Bool {
        token.count >= 16 && token.count <= 128 && token.allSatisfy(\.isHexDigit)
    }
}
