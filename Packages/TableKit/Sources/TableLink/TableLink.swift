import Foundation

/// Where a table is and the tokens to sit at it, from the link the table prints and copies
/// (`fineprint://table?host=…&port=…&token=…&relay=…`, nat20-table `listener.ts`).
///
/// The seat token goes into the page's address; the relay token, when there is one, stays in Swift
/// and never reaches the page (docs/system-design.md §4.3).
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

    /// The page, served by the table, with the seat token and nothing else; `app` tells the page that
    /// the app's own «leave» button stands at its top left.
    public var pageURL: URL {
        var parts = base(scheme: "http")
        parts.path = "/index.html"
        parts.queryItems = [
            URLQueryItem(name: "port", value: String(port)), URLQueryItem(name: "token", value: seatToken),
            URLQueryItem(name: "app", value: "fineprint"),
        ]
        return parts.url ?? URL(fileURLWithPath: "/")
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
