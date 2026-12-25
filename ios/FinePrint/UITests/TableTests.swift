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

    /// A line that lands never moves the page of a player who scrolled back to read; at the foot the
    /// story follows the lines, and the player's own answer returns to it.
    func testANewLineLeavesTheReaderWhereTheyAre() throws {
        let table = try FakeTable(party: Self.party, Self.told)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.staticTexts[Self.tale(12)].waitForExistence(timeout: 10))
        app.swipeDown()
        let reading = try XCTUnwrap((1...12).map { app.staticTexts[Self.tale($0)] }.first { $0.exists && $0.isHittable })
        let (line, stood) = (reading.label, reading.frame.minY)
        // Three lines land, and the wait after them says they did.
        table.play((14...16).map(Self.telling) + [Self.thinking("kit")])
        let wait = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Thinking: Kit'")).firstMatch
        XCTAssertTrue(wait.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts[line].frame.minY, stood, accuracy: 2, "the page moved under the reader")
        keep(app, "lines landed under a reader")
        // At the foot again, the story follows.
        wait.tap()
        XCTAssertTrue(hittable(app.staticTexts[Self.tale(16)]))
        table.play([Self.telling(17), Self.telling(18)])
        XCTAssertTrue(hittable(app.staticTexts[Self.tale(18)]))
        // Scrolled back once more, the player's own words lead to the foot.
        app.swipeDown()
        table.play([#"{"seq":19,"event":{"kind":"said","intent":{"kind":"text","text":"I knock."},"text":"I knock."}}"#])
        XCTAssertTrue(hittable(app.staticTexts["I knock."]))
    }

    private func hittable(_ element: XCUIElement) -> Bool {
        let shown = expectation(for: NSPredicate(format: "exists == true AND hittable == true"), evaluatedWith: element)
        return XCTWaiter().wait(for: [shown], timeout: 5) == .completed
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
    private static func tale(_ number: Int) -> String {
        "\(number). The mill stands still over the black water, and nobody at the door says a word about the light in the loft."
    }
    private static func telling(_ number: Int) -> String {
        #"{"seq":\#(number),"event":{"kind":"narration","speaker":"dm","text":"\#(tale(number))"}}"#
    }
    private static func thinking(_ who: String) -> String {
        #"{"message":{"type":"busy","on":"\#(who) is thinking","who":["\#(who)"],"lands":"\#(who)"}}"#
    }
    /// Enough of a story to scroll back in, and the hero's health.
    private static var told: [String] {
        let me =
            #"{"conditions":[],"effects":[],"handle":"bren","hp":17,"hp_max":20,"life_state":"conscious","name":"Bren","temp_hp":0}"#
        let panel = #"{"creatures":[],"down":[],"mode":"explore","next":[],"me":\#(me)}"#
        return (1...12).map(telling) + [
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
        app.buttons["sheet.done"].tap()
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

    /// The bag (docs/inventory-design.md §4): what was found opens the sheet, a thing opens in place to
    /// its buttons, and "Give…" asks whom.
    func testAFoundThingOpensTheBagAndIsGiven() throws {
        let table = try FakeTable(tape: "bag-ru", upTo: 7)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.buttons["dock.search"].waitForExistence(timeout: 10))
        keep(app, "after the fight, search and found")
        app.buttons["story.found"].tap()
        let things = app.buttons.matching(identifier: "bag.thing")
        XCTAssertTrue(things.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(things.count, 5)
        keep(app, "the bag")
        app.buttons["Плащ-оберег"].tap()
        XCTAssertTrue(app.buttons["Надеть"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["bag.give"].isHittable, "an opened thing shows its buttons with no scrolling")
        keep(app, "the cloak open")
        app.buttons["bag.give"].tap()
        XCTAssertTrue(app.buttons["give.torva"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["give.osric_hale"].exists, "the reeve is not of the party")
        keep(app, "give to whom")
        app.buttons["give.torva"].tap()
        XCTAssertTrue(app.buttons["bag.give"].waitForNonExistence(timeout: 5), "the sheet closes with the hero's words")
        XCTAssertTrue(app.buttons["story.found"].exists)
        XCTAssertFalse(app.buttons["dock.search"].exists, "the words went to the table, which has the turn now")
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
