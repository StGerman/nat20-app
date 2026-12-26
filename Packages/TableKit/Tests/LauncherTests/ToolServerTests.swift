import Foundation
import Seat
import Testing

@testable import Launcher

/// Claude's tools (design §5.1): JSON-RPC in, the launcher's own calls, MCP content out.
struct ToolServerTests {
    private func send(_ server: ToolServer, _ message: String) async throws -> JSONValue {
        let reply = try #require(await server.respond(to: Data(message.utf8)))
        return try JSONDecoder().decode(JSONValue.self, from: reply)
    }

    private func call(_ server: ToolServer, _ tool: String, _ arguments: String = "{}") async throws -> JSONValue {
        let message = #"{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"\#(tool)","arguments":\#(arguments)}}"#
        let reply = try await send(server, message)
        return try #require(reply["result"])
    }

    private func text(_ result: JSONValue) -> String {
        result["content"]?.array?.first?["text"]?.string ?? ""
    }

    @Test func initializeAnswersTheVersionAskedWhenItSpeaksIt() async throws {
        let server = ToolServer(launcher: try Bench().launcher, version: "0.1.0")
        let asked = #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26"}}"#
        let reply = try await send(server, asked)
        #expect(reply["id"] == .number(1))
        #expect(reply["result"]?["protocolVersion"]?.string == "2025-03-26")
        #expect(reply["result"]?["serverInfo"]?["name"]?.string == "fine-print-table")
        #expect(reply["result"]?["capabilities"]?["tools"] == .object([:]))
        let unknown = #"{"jsonrpc":"2.0","id":2,"method":"initialize","params":{"protocolVersion":"2099-01-01"}}"#
        #expect(try await send(server, unknown)["result"]?["protocolVersion"]?.string == "2025-06-18")
    }

    @Test func theFiveToolsAreListed() async throws {
        let server = ToolServer(launcher: try Bench().launcher, version: "0.1.0")
        let reply = try await send(server, #"{"jsonrpc":"2.0","id":"a","method":"tools/list"}"#)
        let tools = try #require(reply["result"]?["tools"]?.array)
        #expect(tools.compactMap { $0["name"]?.string } == ["table_status", "table_choices", "open_table", "table_code", "stop_table"])
        #expect(tools.allSatisfy { $0["inputSchema"]?["type"]?.string == "object" })
    }

    @Test func aNotificationHasNoAnswer() async throws {
        let server = ToolServer(launcher: try Bench().launcher, version: "0.1.0")
        #expect(await server.respond(to: Data(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#.utf8)) == nil)
    }

    @Test func badMessagesGetJSONRPCErrors() async throws {
        let server = ToolServer(launcher: try Bench().launcher, version: "0.1.0")
        #expect(try await send(server, "not json")["error"]?["code"] == .number(-32_700))
        let unknown = try await send(server, #"{"jsonrpc":"2.0","id":3,"method":"resources/list"}"#)
        #expect(unknown["error"]?["code"] == .number(-32_601))
        let nameless = try await send(server, #"{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{}}"#)
        #expect(nameless["error"]?["code"] == .number(-32_602))
        let whatless = try await send(
            server, #"{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"open_table","arguments":{}}}"#)
        #expect(whatless["error"]?["code"] == .number(-32_602))
    }

    @Test func openTableAnswersWithTheLinkAndTheCode() async throws {
        let bench = try Bench()
        let server = ToolServer(launcher: bench.launcher, version: "0.1.0") { _, doodle in Data([0x89, 0x50]) + (doodle ?? Data()) }
        let result = try await call(server, "open_table", #"{"what":"the_silent_mill","hero":"korney"}"#)
        #expect(result["isError"] == .bool(false))
        #expect(text(result).contains("fineprint://table?table=t1"))
        let image = try #require(result["content"]?.array?.last)
        #expect(image["type"]?.string == "image")
        #expect(image["mimeType"]?.string == "image/png")
        #expect(image["data"]?.string == (Data([0x89, 0x50]) + Data("korney".utf8)).base64EncodedString())
        #expect(bench.admin.opened.read { $0 } == [.adventure(.init(adventure: "the_silent_mill", hero: "korney"))])
        let again = try await call(server, "table_code")
        #expect(text(again).hasPrefix("The Silent Mill (t1), waiting."))
    }

    @Test func openTableTakesTheTablesLanguage() async throws {
        let bench = try Bench()
        let server = ToolServer(launcher: bench.launcher, version: "0.1.0")
        _ = try await call(server, "open_table", #"{"what":"the_silent_mill","language":"ru"}"#)
        #expect(bench.admin.opened.read { $0 } == [.adventure(.init(adventure: "the_silent_mill", language: .ru))])
    }

    @Test func aRefusedToolIsAnErrorResultInPlainWords() async throws {
        let bench = try Bench()
        let server = ToolServer(launcher: bench.launcher, version: "0.1.0")
        let none = try await call(server, "stop_table")
        #expect(none["isError"] == .bool(true))
        #expect(text(none) == "No table is open from the menu.")
        _ = try await call(server, "open_table", #"{"what":"arrivals","language":"ru"}"#)
        bench.admin.play("t1")
        let playing = try await call(server, "stop_table")
        #expect(text(playing) == "The Silent Mill is in play. Stopping it ends the game.")
        let stopped = try await call(server, "stop_table", #"{"stop_game":true}"#)
        #expect(text(stopped) == "The table is stopped.")
        #expect(bench.admin.opened.read { $0 } == [.arrivals(.init(language: .ru))])
    }

    @Test func statusAndChoicesAreJSON() async throws {
        let bench = try Bench()
        let server = ToolServer(launcher: bench.launcher, version: "0.1.0")
        let idle = try JSONDecoder().decode(JSONValue.self, from: Data(text(try await call(server, "table_status")).utf8))
        #expect(idle["state"]?.string == "idle")
        #expect(idle["checkout"]?["branch"]?.string == "main")
        _ = try await call(server, "open_table", #"{"what":"the_silent_mill"}"#)
        let open = try JSONDecoder().decode(JSONValue.self, from: Data(text(try await call(server, "table_status")).utf8))
        #expect(open["state"]?.string == "open")
        #expect(open["table"]?["id"]?.string == "t1")
        let listed = try JSONDecoder().decode(JSONValue.self, from: Data(text(try await call(server, "table_choices")).utf8))
        #expect(listed["fresh"] == .bool(true))
        #expect(listed["adventures"]?.array?.first?["hero"]?.string == "bren")
    }
}
