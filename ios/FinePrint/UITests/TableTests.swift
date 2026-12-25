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
        XCTAssertTrue(app.buttons["dock.folded"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.otherElements["dock.whole"].exists)
        keep(app, "dock folded")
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
