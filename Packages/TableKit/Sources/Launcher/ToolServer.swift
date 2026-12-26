import Foundation
import Seat

/// Claude's tools (design §5.1): MCP's JSON-RPC over the launcher, the same actor the menu calls.
/// The HTTP listener on `127.0.0.1` and its token are the app's; this answers one message's body.
public struct ToolServer: Sendable {
    let launcher: Launcher
    /// The code as a PNG for a link and the hero's drawn head; nil when the app draws none (tests, a build without Core Image).
    let picture: @Sendable (String, Data?) -> Data?
    let version: String

    /// The protocol versions this server speaks, newest first.
    static let versions = ["2025-06-18", "2025-03-26"]

    public init(launcher: Launcher, version: String, picture: @escaping @Sendable (String, Data?) -> Data? = { _, _ in nil }) {
        self.launcher = launcher
        self.version = version
        self.picture = picture
    }

    /// The answer to one JSON-RPC message; nil for a notification, which has none.
    public func respond(to body: Data) async -> Data? {
        guard let message = try? JSONDecoder().decode(JSONValue.self, from: body), let method = message["method"]?.string else {
            return encode(.object(["jsonrpc": .string("2.0"), "id": .null, "error": rpcError(-32_700, "Not a JSON-RPC message.")]))
        }
        guard let id = message["id"] else { return nil }
        let reply: JSONValue
        do {
            reply = .object(["jsonrpc": .string("2.0"), "id": id, "result": try await result(method, message["params"])])
        } catch let failure as RPCError {
            reply = .object(["jsonrpc": .string("2.0"), "id": id, "error": rpcError(failure.code, failure.message)])
        } catch {
            reply = .object(["jsonrpc": .string("2.0"), "id": id, "error": rpcError(-32_603, "\(error)")])
        }
        return encode(reply)
    }

    private func result(_ method: String, _ params: JSONValue?) async throws -> JSONValue {
        switch method {
        case "initialize": initialize(params)
        case "ping": .object([:])
        case "tools/list": .object(["tools": try Self.tools()])
        case "tools/call": try await call(params)
        default: throw RPCError(code: -32_601, message: "No method \(method).")
        }
    }

    private func initialize(_ params: JSONValue?) -> JSONValue {
        let asked = params?["protocolVersion"]?.string ?? ""
        let version = Self.versions.contains(asked) ? asked : Self.versions[0]
        return .object([
            "protocolVersion": .string(version),
            "capabilities": .object(["tools": .object([:])]),
            "serverInfo": .object(["name": .string("fine-print-table"), "version": .string(self.version)]),
            "instructions": .string(
                "Opens a Fine Print table on this Mac the way its menu-bar launcher does: pull, build, start, open, and the code "
                    + "the iPhone scans. One table at a time; a game in play is stopped only with stop_game."),
        ])
    }

    private func call(_ params: JSONValue?) async throws -> JSONValue {
        guard let name = params?["name"]?.string else { throw RPCError(code: -32_602, message: "tools/call needs a name.") }
        let arguments = params?["arguments"] ?? .object([:])
        let calls = ToolCalls(launcher: launcher, picture: picture)
        do {
            return try await calls.run(name, arguments)
        } catch let failure as LauncherFailure {
            return ToolCalls.answer([failure.words] + failure.log, isError: true)
        }
    }

    private func rpcError(_ code: Int, _ message: String) -> JSONValue {
        .object(["code": .number(Double(code)), "message": .string(message)])
    }

    private func encode(_ value: JSONValue) -> Data? {
        try? JSONEncoder().encode(value)
    }

    static func tools() throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: Data(toolList.utf8))
    }
}

/// A JSON-RPC error.
struct RPCError: Error {
    let code: Int
    let message: String
}
