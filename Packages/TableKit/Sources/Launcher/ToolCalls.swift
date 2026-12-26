import Foundation
import Seat

/// What each tool does: the launcher's own calls, and their answers as MCP content.
struct ToolCalls: Sendable {
    let launcher: Launcher
    let picture: @Sendable (String, Data?) -> Data?

    func run(_ name: String, _ arguments: JSONValue) async throws -> JSONValue {
        switch name {
        case "table_status": return try await status()
        case "table_choices": return try await choices()
        case "open_table": return try await open(arguments)
        case "table_code": return try await code()
        case "stop_table":
            try await launcher.stop(consent: Consent(stopGame: arguments["stop_game"] == .bool(true)))
            return Self.answer(["The table is stopped."])
        default: throw RPCError(code: -32_602, message: "No tool \(name).")
        }
    }

    private func status() async throws -> JSONValue {
        let state = await launcher.refresh()
        let checkout = await launcher.lookAtCheckout(fetch: false)
        let report = StatusReport(state, checkout: checkout)
        return Self.answer([try Self.json(report)])
    }

    private func choices() async throws -> JSONValue {
        let (choices, fresh) = await launcher.choices()
        let listed = Listed(adventures: choices.adventures, heroes: choices.heroes, fresh: fresh)
        return Self.answer([try Self.json(listed)])
    }

    private func open(_ arguments: JSONValue) async throws -> JSONValue {
        guard let what = arguments["what"]?.string, !what.isEmpty else {
            throw RPCError(code: -32_602, message: "open_table needs what: arrivals or an adventure's id.")
        }
        let language = Admin.Language(rawValue: arguments["language"]?.string ?? "en")
        let choice: Choice =
            what == "arrivals"
            ? .arrivals(language)
            : .adventure(what, hero: arguments["hero"]?.string, language: language)
        // Only a JSON true says yes: "false" or 1 does not stop a game.
        let consent = Consent(
            stopGame: arguments["stop_game"] == .bool(true), stopOutsideServer: arguments["stop_outside_server"] == .bool(true))
        let opened = try await launcher.open(choice, consent: consent, byClaude: true)
        return await withCode(opened, lead: "Opened \(opened.table.title) (\(opened.table.id)). Point the iPhone's camera at the code.")
    }

    private func code() async throws -> JSONValue {
        await launcher.refresh()
        guard let opened = await launcher.table else { throw LauncherFailure.noTable }
        return await withCode(opened, lead: "\(opened.table.title) (\(opened.table.id)), \(opened.table.state.rawValue).")
    }

    private func withCode(_ opened: Admin.TableOpened, lead: String) async -> JSONValue {
        var content: [JSONValue] = [Self.text("\(lead)\n\(opened.link)")]
        if let png = picture(opened.link, await launcher.seatedDoodle()) {
            content.append(
                .object(["type": .string("image"), "data": .string(png.base64EncodedString()), "mimeType": .string("image/png")]))
        }
        return .object(["content": .array(content), "isError": .bool(false)])
    }

    static func answer(_ lines: [String], isError: Bool = false) -> JSONValue {
        .object(["content": .array([text(lines.joined(separator: "\n"))]), "isError": .bool(isError)])
    }

    static func text(_ text: String) -> JSONValue {
        .object(["type": .string("text"), "text": .string(text)])
    }

    static func json(_ value: some Encodable) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return String(bytes: try encoder.encode(value), encoding: .utf8) ?? ""
    }
}

/// `table_choices`'s answer.
struct Listed: Encodable {
    let adventures: [Admin.AdventureInfo]
    let heroes: [Admin.HeroInfo]
    let fresh: Bool
}

/// `table_status`'s answer.
struct StatusReport: Encodable {
    let state: String
    var step: String?
    var line: String?
    var table: Admin.TableInfo?
    var failure: String?
    var log: [String]?
    let checkout: CheckoutState?

    init(_ state: LauncherState, checkout: CheckoutState?) {
        self.checkout = checkout
        switch state {
        case .idle:
            self.state = "idle"
        case .opening(let step, _, let line):
            self.state = "opening"
            self.step = step.rawValue
            self.line = line
        case .open(let opened):
            self.state = "open"
            table = opened.table
        case .failed(let failure):
            self.state = "failed"
            self.failure = failure.words
            log = failure.log
        }
    }
}
