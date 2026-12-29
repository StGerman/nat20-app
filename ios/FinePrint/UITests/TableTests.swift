import XCTest

/// At the table (spec F2, F4): leave and return by Continue, and the dock folded with no question
/// open and whole when one opens, against a fake table playing a recorded tape.
@MainActor
final class TableTests: AppTestCase {
    func testTheDockFoldsWithNoQuestionOpen() throws {
        let table = try FakeTable(tape: "green", upTo: 5)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["dock.waiting"].waitForExistence(timeout: patience))
        XCTAssertFalse(app.otherElements["dock.whole"].exists)
        keep(app, "dock folded")
    }

    /// Decision 38: the story holds a row for the one whose line comes next, the dock says who thinks,
    /// and scrolled back it leads to the foot again.
    func testWhoIsThinkingShowsInTheStoryAndTheDock() throws {
        let table = try FakeTable(
            party: Tale.party,
            Tale.told + [
                #"{"message":{"type":"busy","on":"Torva is thinking","who":["kit","torva"],"lands":"torva"}}"#
            ])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        let row = app.descendants(matching: .any)["story.waiting"]
        XCTAssertTrue(row.waitForExistence(timeout: patience))
        XCTAssertEqual(row.label, "Torva is thinking")
        let dock = app.descendants(matching: .any)["dock.waiting"]
        XCTAssertEqual(dock.label, "Not your turn yet. Thinking: Kit, Torva")
        XCTAssertFalse(app.buttons["dock.waiting"].exists, "nothing to go back to at the foot")
        keep(app, "who is thinking")
        XCTAssertTrue(scrollsBack(app, off: row))
        XCTAssertTrue(app.buttons["dock.waiting"].waitForExistence(timeout: patience))
        keep(app, "who is thinking, scrolled back")
        app.buttons["dock.waiting"].tap()
        XCTAssertTrue(app.buttons["dock.waiting"].waitForNonExistence(timeout: patience))
        XCTAssertTrue(hittable(row))
    }

    /// Decisions 44, 45, 47: the player's own words stand at the right with their face, everyone else's at one edge at the left.
    func testThePlayersOwnWordsStandAtTheRight() throws {
        let long = "She came through the water meadow with a red kerchief on, and she did not look at the mill once."
        let table = try FakeTable(
            party: Tale.party,
            Tale.told + [
                Tale.speech(15, "kit", "Then she passed you on the road, Sergeant?"), Tale.saying(16, long),
                Tale.speech(17, "ilsa", "It is two days from here."), Tale.speech(18, "kit", "Two and a half."),
            ])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        let (mine, short) = (app.staticTexts[long], app.staticTexts["I knock."])
        XCTAssertTrue(mine.waitForExistence(timeout: patience))
        XCTAssertTrue(short.waitForExistence(timeout: patience))
        let theirs = app.staticTexts["It is two days from here."]
        XCTAssertTrue(theirs.waitForExistence(timeout: patience))
        XCTAssertGreaterThan(short.frame.minX, app.frame.midX, "a short line hugs the right")
        XCTAssertEqual(short.frame.maxX, mine.frame.maxX, accuracy: 24, "both end by the face")
        XCTAssertGreaterThan(mine.frame.minX, theirs.frame.minX + 8, "a long line still stands off the left")
        XCTAssertLessThan(theirs.frame.minX, app.frame.width / 4)
        let again = app.staticTexts["Two and a half."]
        XCTAssertTrue(again.waitForExistence(timeout: patience))
        XCTAssertEqual(theirs.frame.minX, again.frame.minX, accuracy: 0.5, "a first line starts where a later one does")
        keep(app, "own words at the right")
    }

    func testAGameThatStoppedOffersTheWayOut() throws {
        let table = try FakeTable(
            party: Tale.party,
            Tale.told + [
                #"{"seq":90,"event":{"kind":"end","text":"The game has stopped: your ChatGPT limit is reached."}}"#
            ])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.buttons["dock.leave"].waitForExistence(timeout: patience))
        keep(app, "the game has stopped")
        // On another page the dock says why, and leads back to the story.
        app.buttons["bar.map"].tap()
        XCTAssertTrue(app.buttons["dock.folded"].waitForExistence(timeout: patience))
        app.buttons["dock.folded"].tap()
        XCTAssertTrue(app.buttons["dock.leave"].waitForExistence(timeout: patience))
        app.buttons["dock.leave"].tap()
        XCTAssertTrue(app.buttons["link.scan"].waitForExistence(timeout: patience))
    }

    func testTheDockOpensWholeWhenAQuestionOpens() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(readToTheMoves(app))
        XCTAssertTrue(app.textFields["dock.field"].exists || app.textViews["dock.field"].exists)
        keep(app, "dock whole")
        // On Who's where the moves leave the yard in view: the open question is one line there.
        app.buttons["bar.land-plot"].tap()
        XCTAssertTrue(app.buttons["dock.folded"].waitForExistence(timeout: patience))
        XCTAssertFalse(app.buttons["dock.hero"].exists, "whole and out of a fight: no health line")
        keep(app, "where, dock folded")
        // On Map the open question stays one line, and a tap on it returns to Story.
        app.buttons["bar.map"].tap()
        XCTAssertTrue(app.buttons["dock.folded"].waitForExistence(timeout: patience))
        app.buttons["dock.folded"].tap()
        XCTAssertTrue(app.otherElements["dock.whole"].waitForExistence(timeout: patience))
        // The hero's portrait beside the empty field is the way to the sheet. Last: the
        // sheet asks the table for a fresh one, which spends the open question, and the fake table never
        // asks again.
        app.buttons["dock.portrait"].tap()
        XCTAssertTrue(app.scrollViews["overlay.hero"].waitForExistence(timeout: patience))
        keep(app, "sheet from the portrait")
        app.buttons["sheet.done"].tap()
        XCTAssertTrue(app.scrollViews["overlay.hero"].waitForNonExistence(timeout: patience))
    }

    func testTheStorytellersVoiceIsChosenInSettings() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-voice", "plain", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.buttons["table.settings"].waitForExistence(timeout: patience))
        app.buttons["table.settings"].tap()
        XCTAssertTrue(app.buttons["settings.voice"].waitForExistence(timeout: patience))
        keep(app, "settings voice")
        app.buttons["settings.voice"].tap()
        XCTAssertTrue(app.buttons["Dare"].waitForExistence(timeout: patience))
        for name in ["Plain", "Fireside", "Appetite", "Defence"] { XCTAssertTrue(app.buttons[name].exists, name) }
        keep(app, "voice choices")
    }

    /// The Narrator's model is one the sign-in offers and the companions' thinking one of three, and the table
    /// hears both before the seat resumes and on a change (nat20-table CON-142).
    func testWhoThinksIsChosenInSettings() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch(
            "-uitest-signed-in", "-uitest-models", "GPT-6.2 Sol|GPT-6.3 Astra", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.buttons["table.settings"].waitForExistence(timeout: patience))
        app.buttons["table.settings"].tap()
        choose(app, "settings.model", "GPT-6.3 Astra")
        choose(app, "settings.thinking", "Long")
        keep(app, "settings who thinks")
        XCTAssertTrue(settles { table.heard.last == #"{"narrator_model":"GPT-6.3 Astra","players_effort":"high","type":"minds"}"# })
        choose(app, "settings.model", "The game's choice")
        choose(app, "settings.thinking", "The game's choice")
        XCTAssertTrue(settles { table.heard.last == #"{"type":"minds"}"# })
        XCTAssertEqual(table.heard.first, #"{"type":"minds"}"#)
    }

    private func choose(_ app: XCUIApplication, _ picker: String, _ name: String) {
        XCTAssertTrue(app.buttons[picker].waitForExistence(timeout: patience))
        app.buttons[picker].tap()
        XCTAssertTrue(app.buttons[name].waitForExistence(timeout: patience))
        app.buttons[name].tap()
    }

    /// The bag (docs/inventory-design.md §4): what was found opens the sheet, a thing opens in place to
    /// its buttons, and "Give…" asks whom.
    func testAFoundThingOpensTheBagAndIsGiven() throws {
        let table = try FakeTable(tape: "bag-ru", upTo: 7)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(readToTheMoves(app))
        XCTAssertTrue(app.buttons["dock.search"].exists)
        keep(app, "after the fight, search and found")
        app.buttons["story.found"].tap()
        let things = app.buttons.matching(identifier: "bag.thing")
        XCTAssertTrue(things.firstMatch.waitForExistence(timeout: patience))
        XCTAssertEqual(things.count, 5)
        keep(app, "the bag")
        app.buttons["Плащ-оберег"].tap()
        XCTAssertTrue(app.buttons["Надеть"].waitForExistence(timeout: patience))
        XCTAssertTrue(hittable(app.buttons["bag.give"]), "an opened thing shows its buttons with no scrolling")
        keep(app, "the cloak open")
        app.buttons["bag.give"].tap()
        XCTAssertTrue(app.buttons["give.torva"].waitForExistence(timeout: patience))
        XCTAssertFalse(app.buttons["give.osric_hale"].exists, "the reeve is not of the party")
        keep(app, "give to whom")
        app.buttons["give.torva"].tap()
        XCTAssertTrue(app.buttons["bag.give"].waitForNonExistence(timeout: patience), "the sheet closes with the hero's words")
        XCTAssertTrue(app.buttons["story.found"].waitForExistence(timeout: patience))
        XCTAssertFalse(app.buttons["dock.search"].exists, "the words went to the table, which has the turn now")
    }

    /// The phone is in English and the table plays in Russian: so does the notice over it.
    func testALostTableIsToldInTheTablesLanguage() throws {
        let table = try FakeTable(tape: "bag-ru", upTo: 7)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(readToTheMoves(app))
        table.stop()
        // The fake table's link is a home network's: it names no way from another one.
        let homeOnly = NSPredicate(format: "label BEGINSWITH %@", "Нет связи. Этот стол открыт только дома.")
        let lost = app.staticTexts.matching(homeOnly).firstMatch
        XCTAssertTrue(lost.waitForExistence(timeout: patience))
        keep(app, "no connection, a Russian table")
    }

    /// How long the way back to the table took, on the developer's screen: a game away from home is measured by it.
    func testTheDeveloperSeesHowFastTheTableCameBack() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(readToTheMoves(app))
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        app.activate()
        XCTAssertTrue(app.buttons["table.settings"].waitForExistence(timeout: 10))
        app.buttons["table.settings"].tap()
        scroll(app, to: app.buttons["Developer"])
        app.buttons["Developer"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["Developer mode"].waitForExistence(timeout: 5))
        let back = app.descendants(matching: .any)["line.cameBack"]
        scroll(app, to: back)
        XCTAssertTrue(back.label.contains("Came back"), back.label)
        XCTAssertFalse(back.label.contains("none yet"), back.label)
        keep(app, "how fast the table came back")
    }

    private func scroll(_ app: XCUIApplication, to element: XCUIElement) {
        for _ in 0..<5 where !(element.waitForExistence(timeout: 2) && element.isHittable) { app.swipeUp() }
        XCTAssertTrue(element.exists)
    }

    func testLeaveReturnsToYourStoriesAndContinueComesBack() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(readToTheMoves(app))
        app.buttons["table.leave"].tap()
        XCTAssertTrue(app.buttons["stories.continue"].waitForExistence(timeout: patience))
        XCTAssertTrue(settles { heard(app).hasSuffix("fade") }, "the bass goes out with the table (design §8.2): \(heard(app))")
        app.buttons["stories.continue"].tap()
        XCTAssertTrue(readToTheMoves(app), "the same moment, rebuilt from seq 0")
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
