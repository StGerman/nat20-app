import Foundation

/// Where a table is and the tokens to sit at it, from the link the table prints and copies
/// (`fineprint://table?host=…&port=…&token=…&relay=…`, nat20-table `listener.ts`).
///
/// The seat token opens the seat wire and fetches the art; the relay token, when there is one, opens
/// the relay wire only (docs/system-design.md §4.3). A link read from a QR code is the same link.
public struct TableLink: Equatable, Sendable {
    public let host: String
    public let port: Int
    public let seatToken: String
    public let relayToken: String?

    public init(host: String, port: Int, seatToken: String, relayToken: String? = nil) {
        self.host = host
        self.port = port
        self.seatToken = seatToken
        self.relayToken = relayToken
    }

    /// Reads a pasted or opened link; nil when it is not a table's.
    public init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parts = URLComponents(string: trimmed), parts.scheme == "fineprint", parts.host == "table" else { return nil }
        var query: [String: String] = [:]
        for item in parts.queryItems ?? [] { query[item.name] = item.value ?? "" }
        guard let host = query["host"], Self.isHost(host),
            let portText = query["port"], let port = Int(portText), (1...65_535).contains(port),
            let token = query["token"], Self.isToken(token)
        else { return nil }
        let relay = query["relay"].flatMap { Self.isToken($0) ? $0 : nil }
        self.init(host: host, port: port, seatToken: token, relayToken: relay)
    }

    /// The seat wire, with the seat token: the one way the game comes in (picture-book system design §5.1).
    public var seatURL: URL {
        var parts = base(scheme: "ws")
        parts.path = "/"
        parts.queryItems = [URLQueryItem(name: "token", value: seatToken)]
        return parts.url ?? URL(fileURLWithPath: "/")
    }

    /// Where the table serves a picture its data named (`plates/…`, `portraits/…`); the seat token goes
    /// in a header, never in the address (system design §7).
    public func artURL(_ path: String) -> URL? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard !parts.isEmpty, parts.allSatisfy({ !$0.isEmpty && $0 != ".." && $0 != "." }) else { return nil }
        var url = base(scheme: "http")
        url.path = "/art/" + path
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
        parts.path = "/relay"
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
        parts.queryItems = items
        return parts.string ?? ""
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

    /// The table's tokens are hex.
    private static func isToken(_ token: String) -> Bool {
        token.count >= 16 && token.count <= 128 && token.allSatisfy(\.isHexDigit)
    }
}
