import Foundation
import Seat
import Testing

@testable import Launcher

/// The tools' door (design §5.1): what the listener on `127.0.0.1:7421` lets through.
struct ToolGateTests {
    private let initialize = #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#

    private func request(_ body: String, method: String = "POST", headers: [String: String] = [:]) -> HTTPRequest {
        var all = ["host": "127.0.0.1:7421", "authorization": "Bearer secret", "content-type": "application/json"]
        all.merge(headers) { $1 }
        return HTTPRequest(method: method, path: "/mcp", headers: all, body: Data(body.utf8))
    }

    private func gate() throws -> ToolGate {
        ToolGate(server: ToolServer(launcher: try Bench().launcher, version: "0.1.0"), token: "secret", port: 7421)
    }

    @Test func aRequestIsReadOnceItIsWhole() throws {
        let text = "POST /mcp HTTP/1.1\r\nHost: 127.0.0.1:7421\r\nContent-Length: 4\r\nAuthorization: Bearer x\r\n\r\nab"
        #expect(try HTTPRequest.parse(Data(text.utf8)) == nil)
        let whole = try #require(try HTTPRequest.parse(Data((text + "cd").utf8)))
        #expect(whole.method == "POST")
        #expect(whole.path == "/mcp")
        #expect(whole.headers["host"] == "127.0.0.1:7421")
        #expect(whole.headers["authorization"] == "Bearer x")
        #expect(whole.body == Data("abcd".utf8))
        #expect(try HTTPRequest.parse(Data("GET /mcp HTTP/1.1\r\n".utf8)) == nil)
    }

    @Test func garbageIsRefused() {
        #expect(throws: HTTPFailure.unreadable) { try HTTPRequest.parse(Data("hello\r\n\r\n".utf8)) }
        #expect(throws: HTTPFailure.tooLarge) {
            try HTTPRequest.parse(Data("POST /mcp HTTP/1.1\r\nContent-Length: 99999999\r\n\r\n".utf8))
        }
    }

    @Test func theToolsAnswerWithTheirToken() async throws {
        let answer = try await gate().answer(request(initialize))
        #expect(answer.status == 200)
        #expect(answer.contentType == "application/json")
        let reply = try JSONDecoder().decode(JSONValue.self, from: answer.body)
        #expect(reply["result"]?["serverInfo"]?["name"]?.string == "fine-print-table")
        let bytes = String(bytes: answer.bytes, encoding: .utf8) ?? ""
        #expect(bytes.hasPrefix("HTTP/1.1 200 OK\r\nContent-Length: \(answer.body.count)\r\n"))
    }

    @Test func aNotificationIsAccepted() async throws {
        let answer = try await gate().answer(request(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#))
        #expect(answer.status == 202)
        #expect(answer.body.isEmpty)
    }

    @Test func theDoorStaysShutToEveryoneElse() async throws {
        let gate = try gate()
        #expect(await gate.answer(request(initialize, headers: ["authorization": "Bearer guess"])).status == 401)
        #expect(await gate.answer(request(initialize, headers: ["authorization": ""])).status == 401)
        #expect(await gate.answer(request(initialize, headers: ["host": "evil.example:7421"])).status == 403)
        #expect(await gate.answer(request(initialize, headers: ["origin": "https://evil.example"])).status == 403)
        #expect(await gate.answer(request(initialize, method: "GET")).status == 405)
        var elsewhere = request(initialize)
        elsewhere.path = "/admin"
        #expect(await gate.answer(elsewhere).status == 404)
    }

    @Test func theTokenIsMadeOnceAndKeptPrivate() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("token-\(UUID().uuidString)/mcp-token")
        let made = try ToolToken.load(file)
        #expect(made.count == 64)
        #expect(try ToolToken.load(file) == made)
        let mode = try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
        #expect(mode == 0o600)
        let command = "claude mcp add --transport http --scope user fine-print-table http://127.0.0.1:7421/mcp"
        #expect(ToolToken.setupCommand(token: "abc", port: 7421) == command + #" --header "Authorization: Bearer abc""#)
    }

    @Test func tokensAreComparedWhole() {
        #expect(ToolGate.same("Bearer abc", "Bearer abc"))
        #expect(!ToolGate.same("Bearer ab", "Bearer abc"))
        #expect(!ToolGate.same("Bearer abcd", "Bearer abc"))
        #expect(!ToolGate.same("", "Bearer abc"))
    }
}
