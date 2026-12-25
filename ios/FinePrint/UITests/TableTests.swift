import XCTest

/// At the table (spec F2, F4): leave and return by Last table, and the dock folded with no question
/// open and whole when one opens, against a fake table playing a recorded tape.
@MainActor
final class TableTests: XCTestCase {
    func testTheDockFoldsWithNoQuestionOpen() throws {
        let table = try FakeTable(tape: "green", upTo: 5)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["dock.waiting"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.otherElements["dock.whole"].exists)
        keep(app, "dock folded")
    }

    /// Decision 38: the story holds a row for the one whose line comes next, the dock says who thinks,
    /// and scrolled back it leads to the foot again.
    func testWhoIsThinkingShowsInTheStoryAndTheDock() throws {
        let table = try FakeTable(
            party: Self.party,
            Self.told + [
                #"{"message":{"type":"busy","on":"Torva is thinking","who":["kit","torva"],"lands":"torva"}}"#
            ])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        let row = app.descendants(matching: .any)["story.waiting"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertEqual(row.label, "Torva is thinking")
        let dock = app.descendants(matching: .any)["dock.waiting"]
        XCTAssertEqual(dock.label, "Not your turn yet. Thinking: Kit, Torva")
        XCTAssertFalse(app.buttons["dock.waiting"].exists, "nothing to go back to at the foot")
        keep(app, "who is thinking")
        app.swipeDown()
        XCTAssertFalse(row.isHittable, "the swipe moved the story")
        XCTAssertTrue(app.buttons["dock.waiting"].waitForExistence(timeout: 5))
        keep(app, "who is thinking, scrolled back")
        app.buttons["dock.waiting"].tap()
        XCTAssertTrue(app.buttons["dock.waiting"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(row.isHittable)
    }

    func testAGameThatStoppedOffersTheWayOut() throws {
        let table = try FakeTable(
            party: Self.party,
            Self.told + [
                #"{"seq":90,"event":{"kind":"end","text":"The game has stopped: your ChatGPT limit is reached."}}"#
            ])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.buttons["dock.leave"].waitForExistence(timeout: 10))
        keep(app, "the game has stopped")
        // On another page the dock says why, and leads back to the story.
        app.buttons["bar.map"].tap()
        XCTAssertTrue(app.buttons["dock.folded"].waitForExistence(timeout: 5))
        app.buttons["dock.folded"].tap()
        XCTAssertTrue(app.buttons["dock.leave"].waitForExistence(timeout: 5))
        app.buttons["dock.leave"].tap()
        XCTAssertTrue(app.buttons["link.scan"].waitForExistence(timeout: 5))
    }

    private static let party = ["bren": "Bren", "ilsa": "Ilsa", "kit": "Kit", "torva": "Torva"]
    /// Enough of a story to scroll back in, and the hero's health.
    private static var told: [String] {
        let tale = "The mill stands still over the black water, and nobody at the door says a word about the light in the loft."
        let me =
            #"{"conditions":[],"effects":[],"handle":"bren","hp":17,"hp_max":20,"life_state":"conscious","name":"Bren","temp_hp":0}"#
        let panel = #"{"creatures":[],"down":[],"mode":"explore","next":[],"me":\#(me)}"#
        return (1...12).map { #"{"seq":\#($0),"event":{"kind":"narration","speaker":"dm","text":"\#(tale)"}}"# } + [
            #"{"seq":13,"event":{"kind":"situation","situation":\#(panel)}}"#, #"{"message":{"type":"unnarrated"}}"#,
        ]
    }

    func testTheDockOpensWholeWhenAQuestionOpens() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.otherElements["dock.whole"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.textFields["dock.field"].exists || app.textViews["dock.field"].exists)
        keep(app, "dock whole")
        // On Who's where the moves leave the yard in view: the open question is one line there.
        app.buttons["bar.land-plot"].tap()
        XCTAssertTrue(app.buttons["dock.folded"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["dock.hero"].exists)
        keep(app, "where, dock folded")
        // On Map the open question stays one line, and a tap on it returns to Story.
        app.buttons["bar.map"].tap()
        XCTAssertTrue(app.buttons["dock.folded"].waitForExistence(timeout: 5))
        app.buttons["dock.folded"].tap()
        XCTAssertTrue(app.otherElements["dock.whole"].waitForExistence(timeout: 5))
        // The hero's health is the dock's first line on every page, and the way to the sheet. Last: the
        // sheet asks the table for a fresh one, which spends the open question, and the fake table never
        // asks again.
        app.buttons["dock.hero"].tap()
        XCTAssertTrue(app.scrollViews["overlay.hero"].waitForExistence(timeout: 5))
        keep(app, "sheet from the health line")
        // Dragged by its top edge to the foot of the screen: a quick swipe is lost on a slow simulator.
        let edge = app.scrollViews["overlay.hero"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02))
        edge.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
        XCTAssertTrue(app.scrollViews["overlay.hero"].waitForNonExistence(timeout: 5))
    }

    func testTheStorytellersVoiceIsChosenInSettings() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-voice", "plain", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.buttons["table.settings"].waitForExistence(timeout: 10))
        app.buttons["table.settings"].tap()
        XCTAssertTrue(app.buttons["settings.voice"].waitForExistence(timeout: 5))
        keep(app, "settings voice")
        app.buttons["settings.voice"].tap()
        XCTAssertTrue(app.buttons["Dare"].waitForExistence(timeout: 5))
        for name in ["Plain", "Fireside", "Appetite", "Defence"] { XCTAssertTrue(app.buttons[name].exists, name) }
        keep(app, "voice choices")
    }

    func testLeaveReturnsToTheLinkAndLastTableComesBack() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.otherElements["dock.whole"].waitForExistence(timeout: 10))
        app.buttons["table.leave"].tap()
        XCTAssertTrue(app.buttons["link.scan"].waitForExistence(timeout: 5))
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.otherElements["dock.whole"].waitForExistence(timeout: 10), "the same moment, rebuilt from seq 0")
    }
}

/// A picture of the screen, kept in the test's results for the tour (design §12).
@MainActor
func keep(_ app: XCUIApplication, _ name: String) {
    let picture = XCTAttachment(screenshot: app.screenshot())
    picture.name = name
    picture.lifetime = .keepAlways
    XCTContext.runActivity(named: name) { $0.add(picture) }
}
