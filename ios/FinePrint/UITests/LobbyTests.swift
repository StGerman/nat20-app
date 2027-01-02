import Network
import XCTest

/// A story in the cloud (nat20-table `docs/design/your-stories-design.md` §5): New story, Begin, and the way back.
@MainActor
final class LobbyTests: AppTestCase {
    func testAStoryBeginsInTheCloudAndWaitsThere() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let lobby = try FakeLobby(table: try table.start())
        defer {
            table.stop()
            lobby.stop()
        }
        let app = launch("-uitest-signed-in", "-uitest-lobby", lobby.address)
        XCTAssertTrue(app.buttons["new.begin"].waitForExistence(timeout: patience), "no story yet: the page to choose one")
        XCTAssertTrue(app.buttons["new.story"].firstMatch.waitForExistence(timeout: patience))
        XCTAssertFalse(app.buttons["new.back"].exists, "there is nowhere to go back to")
        keep(app, "new story")
        app.buttons["new.begin"].tap()
        XCTAssertTrue(readToTheMoves(app))
        XCTAssertTrue(lobby.heard.contains { $0.contains(#""kind":"new""#) && $0.contains(#""adventure":"the_silent_mill""#) })
        app.buttons["table.leave"].firstMatch.tap()
        XCTAssertTrue(app.buttons["stories.continue"].waitForExistence(timeout: patience))
        XCTAssertFalse(app.staticTexts["stories.note"].label.contains("Mac"), "a cloud story says nothing of where it is")
        keep(app, "a cloud story")
        app.buttons["stories.continue"].tap()
        XCTAssertTrue(readToTheMoves(app))
        XCTAssertTrue(lobby.heard.contains { $0.contains(#""kind":"continue""#) && $0.contains(#""story":"s1""#) })
    }

    func testAPlayerTheLobbyNoLongerKnowsIsSentToSignIn() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let lobby = try FakeLobby(table: try table.start())
        defer { lobby.stop() }
        let app = launch("-uitest-signed-in", "-uitest-lobby", lobby.address)
        XCTAssertTrue(app.buttons["new.begin"].waitForExistence(timeout: patience))
        app.buttons["new.begin"].tap()
        XCTAssertTrue(readToTheMoves(app))
        lobby.forget()
        table.stop()
        XCTAssertTrue(app.staticTexts["stories.note"].waitForExistence(timeout: patience + 30), "the table can't come back")
        XCTAssertTrue(app.staticTexts["stories.note"].label.contains("sign in"))
        XCTAssertTrue(app.buttons["Sign in with ChatGPT"].exists)
    }

    func testANewPhoneFindsTheStoriesOfItsPlayer() throws {
        let lobby = try FakeLobby(table: nil, begun: true)
        defer { lobby.stop() }
        let app = launch("-uitest-signed-in", "-uitest-lobby", lobby.address)
        XCTAssertTrue(app.buttons["stories.continue"].waitForExistence(timeout: patience))
        XCTAssertTrue(app.buttons["stories.new"].exists)
        app.staticTexts["link.line"].press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: patience), "the only story can go too")
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.alerts.buttons["Delete"].waitForExistence(timeout: patience))
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["new.begin"].waitForExistence(timeout: patience))
    }

    func testAStoryOpensWhileAnotherIsDeleted() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let lobby = try FakeLobby(table: try table.start(), begun: true, two: true)
        defer {
            table.stop()
            lobby.stop()
        }
        let app = launch("-uitest-signed-in", "-uitest-lobby", lobby.address)
        XCTAssertTrue(app.buttons["stories.line"].waitForExistence(timeout: patience))
        app.buttons["stories.line"].press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: patience))
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.alerts.buttons["Delete"].waitForExistence(timeout: patience))
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(settles { lobby.heard.contains { $0.hasPrefix("DELETE /stories/s2") } })
        app.buttons["stories.continue"].tap()
        XCTAssertTrue(readToTheMoves(app), "the end of the one does not stop the other on its way")
    }

    func testANewHeroIsMadeFirst() throws {
        let lobby = try FakeLobby(table: nil)
        defer { lobby.stop() }
        let app = launch("-uitest-signed-in", "-uitest-lobby", lobby.address)
        XCTAssertTrue(app.buttons["new.hero"].firstMatch.waitForExistence(timeout: patience))
        XCTAssertEqual(app.buttons["new.begin"].label, "Begin")
        let all = app.buttons.matching(identifier: "new.hero")
        XCTAssertEqual(all.count, 3, "the story's own, the player's, and a new one")
        all.element(boundBy: 2).tap()
        XCTAssertEqual(app.buttons["new.begin"].label, "Make a hero")
        app.buttons["new.begin"].tap()
        XCTAssertTrue(app.staticTexts["new.note"].waitForExistence(timeout: patience))
        XCTAssertTrue(settles { app.staticTexts["new.note"].label.hasPrefix("Too many people") })
        keep(app, "no room for another table")
    }

    func testAVisitThatIsLostIsSaidWhereItBegan() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let lobby = try FakeLobby(table: try table.start())
        defer { lobby.stop() }
        let app = launch("-uitest-signed-in", "-uitest-lobby", lobby.address)
        XCTAssertTrue(app.buttons["new.hero"].firstMatch.waitForExistence(timeout: patience))
        app.buttons.matching(identifier: "new.hero").element(boundBy: 2).tap()
        app.buttons["new.begin"].tap()
        XCTAssertTrue(app.buttons["table.leave"].firstMatch.waitForExistence(timeout: patience))
        lobby.opens("fineprint://table?host=127.0.0.1&port=9&token=0123456789abcdef0123456789abcdef")
        table.stop()
        XCTAssertTrue(app.staticTexts["new.note"].waitForExistence(timeout: patience + 30), "its table can't come back")
        XCTAssertTrue(app.staticTexts["new.note"].label.contains("were not kept"))
        XCTAssertEqual(app.buttons["new.begin"].label, "Make a hero")
        keep(app, "a visit lost")
    }

    func testWhatIsPickedStaysWhileItsStoryOpens() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let lobby = try FakeLobby(table: try table.start())
        defer { lobby.stop() }
        let app = launch("-uitest-signed-in", "-uitest-lobby", lobby.address)
        XCTAssertTrue(app.buttons["new.story"].firstMatch.waitForExistence(timeout: patience))
        lobby.refusesHeroes()
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(settles { lobby.holdsHeroes }, "the page asks again as it comes back")
        app.buttons["new.begin"].tap()
        XCTAssertTrue(settles { lobby.refused })
        XCTAssertFalse(app.buttons["new.story"].firstMatch.waitForNonExistence(timeout: 2), "what was picked stays")
        lobby.opensWhatWaits()
        XCTAssertTrue(readToTheMoves(app))
        table.stop()
    }

    func testALobbyThatDoesNotAnswerIsSaid() throws {
        let app = launch("-uitest-signed-in", "-uitest-lobby", "http://127.0.0.1:9")
        XCTAssertTrue(app.staticTexts["new.note"].waitForExistence(timeout: patience))
        XCTAssertTrue(app.staticTexts["new.note"].label.hasPrefix("No connection"))
        XCTAssertEqual(app.buttons["new.begin"].label, "Try again")
        app.buttons["new.scan"].tap()
        XCTAssertTrue(app.buttons["link.back"].waitForExistence(timeout: patience), "a story on a Mac needs no lobby")
    }
}

/// The lobby on 127.0.0.1: one story to begin, one hero of the player's own, and `table` for whoever opens one.
final class FakeLobby: @unchecked Sendable {
    private let listener: NWListener
    private let queue = DispatchQueue(label: "fake-lobby")
    private var asked: [String] = []
    /// Nil when it has no room for another table.
    private var table: String?
    /// The player has a story here: from the first one opened on.
    private var begun: Bool
    /// And a second one, whose deletion is answered only while the first is on its way to the screen.
    private var two: Bool
    private var held: (() -> Void)?
    /// The next question for the heroes is refused once a story is asked for, whose answer waits in `held`.
    private var refusing = false
    private var refusal: (() -> Void)?
    private var refusals = 0
    /// It knows the player's account.
    private var knows = true
    /// Who signs in next with ChatGPT, whose token endpoint this is too: Ann, who is here already, or Ben.
    private let next: Player

    enum Player: String {
        case ann = "eyJzdWIiOiJhbm4ifQ"
        case ben = "eyJzdWIiOiJiZW4ifQ"
    }

    init(table: String?, begun: Bool = false, two: Bool = false, next: Player = .ann) throws {
        (self.table, self.begun, self.two, self.next) = (table, begun, two, next)
        listener = try NWListener(using: .tcp, on: .any)
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { if case .ready = $0 { ready.signal() } }
        listener.newConnectionHandler = { [weak self] in self?.serve($0) }
        listener.start(queue: queue)
        guard ready.wait(timeout: .now() + 5) == .success else { throw FakeTableError.noPort }
    }

    var address: String { "http://127.0.0.1:\(listener.port?.rawValue ?? 0)" }

    /// Every request as it came, its body with it.
    var heard: [String] { queue.sync { asked } }

    /// Whoever asks from now on gets this table.
    func opens(_ table: String) { queue.sync { self.table = table } }

    /// The player's account is gone here.
    func forget() { queue.sync { knows = false } }

    func refusesHeroes() { queue.sync { refusing = true } }

    var holdsHeroes: Bool { queue.sync { refusal != nil } }
    var refused: Bool { queue.sync { refusals > 0 } }

    func opensWhatWaits() {
        queue.sync {
            held?()
            (held, refusing) = (nil, false)
        }
    }

    func stop() { listener.cancel() }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        read(connection, Data())
    }

    /// Reads on until the body is as long as its header says.
    private func read(_ connection: NWConnection, _ before: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, done, _ in
            guard let self else { return }
            let all = before + (data ?? Data())
            let text = String(bytes: all, encoding: .utf8) ?? ""
            let parts = text.components(separatedBy: "\r\n\r\n")
            let length = text.lowercased().components(separatedBy: "content-length: ").dropFirst().first?.prefix { $0.isNumber }
            guard parts.count > 1, parts[1].utf8.count >= length.flatMap({ Int($0) }) ?? 0 else {
                if !done { read(connection, all) }
                return
            }
            asked.append(text)
            let (status, body) = answer(text)
            let head = "HTTP/1.1 \(status) X\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n"
            let send = {
                connection.send(content: Data((head + body).utf8), completion: .contentProcessed { _ in connection.cancel() })
            }
            if refusing, text.hasPrefix("GET /heroes") || text.hasPrefix("POST /open") {
                if text.hasPrefix("POST") { held = send } else { refusal = { self.refuse(connection) } }
                if held != nil { refusal?() }
            } else if text.hasPrefix("DELETE /stories/s2") {
                held = send
            } else if let held, text.hasPrefix("POST /open") {
                held()
                self.held = nil
                queue.asyncAfter(deadline: .now() + 2, execute: send)
            } else {
                send()
            }
        }
    }

    private func refuse(_ connection: NWConnection) {
        refusals += 1
        connection.send(content: Data("HTTP/1.1 500 X\r\nContent-Length: 0\r\n\r\n".utf8), completion: .idempotent)
    }

    private func answer(_ request: String) -> (Int, String) {
        let path = request.split(separator: " ").dropFirst().first ?? ""
        if let answer = signIn(request, path) { return answer }
        if !knows { return (401, #"{"code":"no_account","message":"No account."}"#) }
        if path.hasPrefix("/adventures") {
            return (
                200,
                #"{"adventures":[{"id":"the_silent_mill","title":"The Silent Mill","line":"The wheel stands still.","#
                    + #""hero":{"id":"bren","name":"Bren"}},"#
                    + #"{"id":"the_lodgers_birthday","title":"The Lodger's Birthday","line":"A party."}]}"#
            )
        }
        if path == "/heroes" {
            return (
                200,
                #"{"heroes":[{"id":"h1","name":"Wren","species":"human","trade":"fighter","level":1,"travelled":false}]}"#
            )
        }
        if path.hasPrefix("/open?wires=") {
            guard let table else { return (503, #"{"code":"host_busy","message":"As many tables run as may."}"#) }
            if request.contains(#""kind":"arrivals""#) { return (200, #"{"link":"\#(table)"}"#) }
            begun = true
            return (200, #"{"story":"s1","link":"\#(table)"}"#)
        }
        if path == "/stories/s1", request.hasPrefix("DELETE") {
            begun = false
            return (200, #"{"id":"s1"}"#)
        }
        if path == "/stories/s2", request.hasPrefix("DELETE") {
            two = false
            return (200, #"{"id":"s2"}"#)
        }
        if path == "/stories" { return (200, #"{"stories":[\#(stories.joined(separator: ","))]}"#) }
        return (404, #"{"code":"not_found","message":"No such picture."}"#)
    }

    private var stories: [String] {
        let one = #"{"id":"s1","title":"The Silent Mill","hero":"Bren","language":"en","last_played":"2027-01-01T20:00:00Z"}"#
        let other = #"{"id":"s2","title":"The Long Road","hero":"Wren","language":"en","last_played":"2026-12-01T20:00:00Z"}"#
        return (begun ? [one] : []) + (two ? [other] : [])
    }

    /// The sign-in the phone had is refused, and the next one is `next`'s, with the stories they have here.
    private func signIn(_ request: String, _ path: Substring) -> (Int, String)? {
        switch path {
        case "/token" where request.contains("grant_type=authorization_code"):
            return (200, #"{"access_token":"A","refresh_token":"R","expires_in":3600,"id_token":"h.\#(next.rawValue).s"}"#)
        case "/token": return (400, #"{"error":"invalid_grant"}"#)
        case "/nonce": return (200, #"{"nonce":"N","expires_in_s":600}"#)
        case "/signup":
            if next == .ben { begun = false }
            return (200, #"{"account_token":"\#(next)"}"#)
        default: return nil
        }
    }
}
