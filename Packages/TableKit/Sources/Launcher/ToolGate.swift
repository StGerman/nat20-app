import Foundation

/// One HTTP/1.1 request, as the tools' listener on `127.0.0.1` reads it (design §5.1).
public struct HTTPRequest: Equatable, Sendable {
    public var method: String
    public var path: String
    /// Header names in lower case.
    public var headers: [String: String]
    public var body: Data

    /// The most a request may hold: the tools' messages are a few hundred bytes.
    static let limit = 1 << 20

    /// The request once `data` holds all of it; nil while more bytes are due.
    public static func parse(_ data: Data) throws -> HTTPRequest? {
        guard let end = data.range(of: Data("\r\n\r\n".utf8)) else {
            if data.count > limit { throw HTTPFailure.tooLarge }
            return nil
        }
        guard let head = String(bytes: data[data.startIndex..<end.lowerBound], encoding: .utf8) else { throw HTTPFailure.unreadable }
        let lines = head.components(separatedBy: "\r\n")
        let first = lines[0].split(separator: " ")
        guard first.count == 3, first[2].hasPrefix("HTTP/1.") else { throw HTTPFailure.unreadable }
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { throw HTTPFailure.unreadable }
            let name = line[..<colon].lowercased()
            headers[name] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        let length = Int(headers["content-length"] ?? "0") ?? -1
        guard (0...limit).contains(length) else { throw HTTPFailure.tooLarge }
        let bodyStart = end.upperBound
        guard data.count - (bodyStart - data.startIndex) >= length else { return nil }
        let body = Data(data[bodyStart..<bodyStart + length])
        return HTTPRequest(method: String(first[0]), path: String(first[1]), headers: headers, body: body)
    }
}

/// Why bytes are not a request.
public enum HTTPFailure: Error, Equatable, Sendable {
    case unreadable, tooLarge
}

/// An answer, written whole and then the connection closed.
public struct HTTPResponse: Equatable, Sendable {
    public var status: Int
    public var body: Data
    public var contentType: String?

    public init(status: Int, body: Data = Data(), contentType: String? = nil) {
        self.status = status
        self.body = body
        self.contentType = contentType
    }

    public static func words(_ status: Int, _ text: String) -> HTTPResponse {
        HTTPResponse(status: status, body: Data((text + "\n").utf8), contentType: "text/plain; charset=utf-8")
    }

    public var bytes: Data {
        var head = "HTTP/1.1 \(status) \(Self.reason(status))\r\nContent-Length: \(body.count)\r\nConnection: close\r\n"
        if let contentType { head += "Content-Type: \(contentType)\r\n" }
        if status == 405 { head += "Allow: POST\r\n" }
        return Data((head + "\r\n").utf8) + body
    }

    private static func reason(_ status: Int) -> String {
        switch status {
        case 200: "OK"
        case 202: "Accepted"
        case 400: "Bad Request"
        case 401: "Unauthorized"
        case 403: "Forbidden"
        case 404: "Not Found"
        case 405: "Method Not Allowed"
        case 413: "Content Too Large"
        default: "Error"
        }
    }
}

/// The door to Claude's tools (design §5.1): `/mcp` only, the loopback host only, no web page's
/// `Origin`, and the tools' own token; then the JSON-RPC handler.
public struct ToolGate: Sendable {
    let server: ToolServer
    let token: String
    let port: Int

    public init(server: ToolServer, token: String, port: Int) {
        self.server = server
        self.token = token
        self.port = port
    }

    public func answer(_ request: HTTPRequest) async -> HTTPResponse {
        guard request.path == "/mcp" else { return .words(404, "Only /mcp is here.") }
        guard let host = request.headers["host"], ["127.0.0.1:\(port)", "localhost:\(port)"].contains(host) else {
            return .words(403, "Only this Mac's own address.")
        }
        guard request.headers["origin"] == nil else { return .words(403, "Not from a web page.") }
        guard Self.same(request.headers["authorization"] ?? "", "Bearer \(token)") else {
            return .words(401, "The tools' token is missing or wrong.")
        }
        guard request.method == "POST" else { return .words(405, "POST a JSON-RPC message.") }
        guard let reply = await server.respond(to: request.body) else { return HTTPResponse(status: 202) }
        return HTTPResponse(status: 200, body: reply, contentType: "application/json")
    }

    /// Compares every byte, so the time taken says nothing of where a guess went wrong.
    static func same(_ given: String, _ expected: String) -> Bool {
        let given = Array(given.utf8)
        let expected = Array(expected.utf8)
        var differ = given.count == expected.count ? 0 : 1
        for index in expected.indices { differ |= Int(expected[index] ^ (index < given.count ? given[index] : 0)) }
        return differ == 0
    }
}

/// The tools' token (design §5.1): made at first start, kept readable by this user only.
public enum ToolToken {
    /// `~/Library/Application Support/Fine Print Table/mcp-token`.
    public static var standard: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let folder = support ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return folder.appendingPathComponent("Fine Print Table/mcp-token")
    }

    /// The token in `file`, made there first if there is none; the file is set to mode 0600 either way.
    public static func load(_ file: URL) throws -> String {
        let manager = FileManager.default
        try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let kept = try? String(contentsOf: file, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines), !kept.isEmpty {
            try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            return kept
        }
        var random = SystemRandomNumberGenerator()
        let token = (0..<32).map { _ in String(format: "%02x", UInt8.random(in: 0...255, using: &random)) }.joined()
        guard manager.createFile(atPath: file.path, contents: Data(token.utf8), attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return token
    }

    /// Settings, "Copy the setup command": Claude Code on this Mac, every folder.
    public static func setupCommand(token: String, port: Int) -> String {
        "claude mcp add --transport http --scope user fine-print-table http://127.0.0.1:\(port)/mcp "
            + "--header \"Authorization: Bearer \(token)\""
    }
}
