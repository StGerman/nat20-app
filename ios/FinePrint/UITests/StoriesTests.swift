import Network
import XCTest

/// Your stories (nat20-table `docs/design/your-stories-design.md`): the page a player comes back to, the
/// lines under it, and what it says of a table that does not answer or is no more.
@MainActor
final class StoriesTests: AppTestCase {
    func testTheStoryPlayedLastIsThePageAndAnotherIsALineAway() throws {
        let (first, second) = (try FakeTable(tape: "green", upTo: 6), try FakeTable(tape: "bag-ru", upTo: 5))
        defer { [first, second].forEach { $0.stop() } }
        let app = launch(
            "-uitest-signed-in", "-uitest-last", try first.start(), "-uitest-camera", "authorized", "-uitest-scan", try second.start())
        leaves(app, by: app.buttons["link.last"])
        XCTAssertFalse(app.buttons["stories.line"].exists, "one story, and nothing else to choose")
        XCTAssertFalse(app.buttons["link.last"].exists, "the last table is the story on the page")
        keep(app, "your stories, one")
        app.buttons["stories.new"].tap()
        XCTAssertTrue(app.buttons["link.back"].waitForExistence(timeout: patience))
        app.buttons["link.scan"].tap()
        XCTAssertTrue(app.buttons["scanner.feed.0"].waitForExistence(timeout: patience))
        leaves(app, by: app.buttons["scanner.feed.0"])
        XCTAssertEqual(app.buttons.matching(identifier: "stories.line").count, 1)
        keep(app, "your stories, two")
        app.buttons["stories.line"].tap()
        XCTAssertTrue(readToTheMoves(app), "a tap on a line goes straight to its table")
    }

    func testAMacThatDoesNotAnswerIsSaidOnThePage() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        leaves(app, by: app.buttons["link.last"])
        table.stop()
        app.buttons["stories.continue"].tap()
        XCTAssertTrue(app.buttons["stories.off"].waitForExistence(timeout: patience))
        XCTAssertTrue(app.staticTexts["stories.note"].label.hasPrefix("This story is on your Mac"))
        XCTAssertEqual(app.buttons["stories.continue"].label, "Try again")
        keep(app, "the Mac does not answer")
        app.buttons["stories.off"].tap()
        XCTAssertTrue(app.alerts.buttons["Keep it"].waitForExistence(timeout: patience))
        keep(app, "take it off?")
        app.alerts.buttons["Take it off"].tap()
        XCTAssertTrue(app.buttons["link.scan"].waitForExistence(timeout: patience), "no stories: the page to scan a code")
    }

    func testATableThatWasClosedIsSaidOnThePage() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let link = try table.start()
        let app = launch("-uitest-signed-in", "-uitest-last", link)
        leaves(app, by: app.buttons["link.last"])
        table.stop()
        let mac = try RefusingMac(at: link, seat: 401, pictures: 401)
        defer { mac.stop() }
        app.buttons["stories.continue"].tap()
        XCTAssertTrue(app.buttons["stories.off"].waitForExistence(timeout: patience))
        XCTAssertTrue(app.staticTexts["stories.note"].label.hasPrefix("This story is no longer on your Mac"))
        XCTAssertFalse(app.buttons["stories.continue"].exists, "there is nothing to go on with")
        keep(app, "the table was closed")
        app.buttons["stories.off"].tap()
        XCTAssertTrue(app.buttons["link.scan"].waitForExistence(timeout: patience))
    }

    /// The Mac is there and knows the story, and could not open it now.
    func testAStoryThatDoesNotOpenIsSaidToBeSafe() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let link = try table.start()
        let app = launch("-uitest-signed-in", "-uitest-last", link)
        leaves(app, by: app.buttons["link.last"])
        table.stop()
        let mac = try RefusingMac(at: link, seat: 503, pictures: 404)
        defer { mac.stop() }
        app.buttons["stories.continue"].tap()
        XCTAssertTrue(settles { app.staticTexts["stories.note"].label.hasPrefix("Your story is safe") })
        XCTAssertFalse(app.buttons["stories.off"].exists, "it is not offered to be let go of")
        XCTAssertEqual(app.buttons["stories.continue"].label, "Try again")
        keep(app, "the story did not open")
    }

    /// The game has changed since, and can't read the story any more: its page leads to a new one.
    func testAStoryThatCanNotBeOpenedLeadsToANewOne() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        leaves(app, by: app.buttons["link.last"])
        let text = "Your story in The Silent Mill can't be opened any more."
        table.play([#"{"event":{"kind":"end","text":"\#(text)","story":"lost"},"seat":"bren","seq":3}"#])
        app.buttons["stories.continue"].tap()
        XCTAssertTrue(reads(app, to: app.buttons["dock.new"]))
        keep(app, "a story that can't be opened")
        app.buttons["dock.new"].tap()
        XCTAssertTrue(app.buttons["link.scan"].waitForExistence(timeout: patience))
        XCTAssertFalse(app.buttons["link.back"].exists, "it is off the list, and there is no other")
    }

    /// The game came to its end while the player was away: they are shown it, and then it leaves the list.
    func testAStoryThatEndedMeanwhileOpensOnItsEnding() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        leaves(app, by: app.buttons["link.last"])
        table.play([#"{"event":{"kind":"end","text":"The adventure is over."},"seat":"bren","seq":3}"#])
        app.buttons["stories.continue"].tap()
        XCTAssertTrue(app.buttons["table.leave"].waitForExistence(timeout: patience), "the table, not the page to scan a code")
        app.buttons["table.leave"].tap()
        XCTAssertTrue(app.buttons["link.scan"].waitForExistence(timeout: patience), "and it is off the list")
    }

    /// The phone put away while the table is on its way: the way back goes on when it is taken up again.
    func testAPhonePutAwayWhileAStoryOpensStillOpensIt() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-wait", "\(Int(patience) * 4)", "-uitest-last", try table.start())
        leaves(app, by: app.buttons["link.last"])
        table.keepsSilent(true)
        app.buttons["stories.continue"].tap()
        XCTAssertTrue(settles { app.staticTexts["link.line"].label == "Opening your story…" })
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: patience))
        table.keepsSilent(false)
        app.activate()
        XCTAssertTrue(readToTheMoves(app), "with no second tap on Continue")
    }

    /// Sits down by this button, sees the story begin, and leaves the table for Your stories.
    private func leaves(_ app: XCUIApplication, by button: XCUIElement) {
        XCTAssertTrue(button.waitForExistence(timeout: patience))
        button.tap()
        XCTAssertTrue(readToTheMoves(app))
        app.buttons["table.leave"].tap()
        XCTAssertTrue(app.buttons["stories.continue"].waitForExistence(timeout: patience))
    }
}

/// The Mac's server where a table used to be: it opens no seat and has no picture, and answers each with
/// this status.
private final class RefusingMac: Sendable {
    private let listener: NWListener

    /// Listens where the table did, and returns once it does. The table's socket may still be closing, and a
    /// listener that met it does not try again, so a new one does.
    init(at link: String, seat: Int, pictures: Int) throws {
        guard let port = URLComponents(string: link)?.queryItems?.first(where: { $0.name == "port" })?.value.flatMap(NWEndpoint.Port.init)
        else { throw FakeTableError.noPort }
        listener = try Self.takes(port, seat: seat, pictures: pictures)
    }

    func stop() { listener.cancel() }

    private static func takes(_ port: NWEndpoint.Port, seat: Int, pictures: Int) throws -> NWListener {
        for _ in 0..<20 {
            let tried = try listens(on: port, seat: seat, pictures: pictures)
            if tried.state == .ready { return tried }
            tried.cancel()
            Thread.sleep(forTimeInterval: 0.5)
        }
        throw FakeTableError.noPort
    }

    /// A listener that is ready, or could not be.
    private static func listens(on port: NWEndpoint.Port, seat: Int, pictures: Int) throws -> NWListener {
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        let listener = try NWListener(using: parameters, on: port)
        let queue = DispatchQueue(label: "refusing-mac")
        listener.newConnectionHandler = { connection in
            connection.start(queue: queue)
            connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { asked, _, _, _ in
                let picture = asked.map { String(bytes: $0, encoding: .utf8)?.contains("/art/") == true } ?? false
                let answer = Data("HTTP/1.1 \(picture ? pictures : seat) No\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
                connection.send(content: answer, completion: .contentProcessed { _ in connection.cancel() })
            }
        }
        let settled = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready, .waiting, .failed: settled.signal()
            default: break
            }
        }
        listener.start(queue: queue)
        _ = settled.wait(timeout: .now() + 5)
        return listener
    }
}
