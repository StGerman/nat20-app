import XCTest

/// A game that another adventure follows at the same table (CON-156): no end page, the next one's title page on
/// the reader's tap, and the new run on another.
@MainActor
final class FollowingTests: AppTestCase {
    func testTheNextAdventuresTitlePageLeadsIntoIt() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = try readsTheLastPage(at: table)
        // Before the tap the phone does not go to the new run by itself, nor when it is taken up again.
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: patience))
        app.activate()
        XCTAssertTrue(app.buttons["dock.turnPage"].waitForExistence(timeout: patience))
        XCTAssertEqual(seats(at: table), 1)
        turnsTheLastPage(app)
        keep(app, "the next adventure")
        app.buttons["following.open"].tap()
        XCTAssertTrue(app.staticTexts[Tale.line(1)].waitForExistence(timeout: patience), "the new run's first page")
        XCTAssertFalse(app.buttons["following.open"].exists)
        XCTAssertEqual(seats(at: table), 2)
    }

    /// Leaving on the title page loses nothing: Your stories keeps the story, and Continue opens what follows.
    func testLeavingOnTheTitlePageKeepsTheWayOn() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        defer { table.stop() }
        let app = try readsTheLastPage(at: table, "-appearance", "dark")
        turnsTheLastPage(app)
        keep(app, "the next adventure, dark")
        // The table's own arrow is under this one: a test finds both, though VoiceOver does not.
        let arrow = app.buttons.matching(identifier: "table.leave").allElementsBoundByIndex.last(where: \.isHittable)
        try XCTUnwrap(arrow).tap()
        XCTAssertTrue(app.buttons["stories.continue"].waitForExistence(timeout: patience))
        app.buttons["stories.continue"].tap()
        XCTAssertTrue(app.staticTexts[Tale.line(1)].waitForExistence(timeout: patience))
    }

    /// The Mac goes to sleep on the title page: the tap leads to Your stories, which says so.
    func testANextAdventureThatDoesNotOpenIsSaidOnYourStories() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let app = try readsTheLastPage(at: table)
        turnsTheLastPage(app)
        table.stop()
        // Anywhere on the page, not on the button alone.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        XCTAssertTrue(app.buttons["stories.off"].waitForExistence(timeout: patience))
        XCTAssertTrue(app.staticTexts["stories.note"].label.hasPrefix("This story is on your Mac"))
    }

    /// Sits down, and reads to the end of a game that The Silent Mill follows; the table has begun it by then.
    private func readsTheLastPage(at table: FakeTable, _ more: String...) throws -> XCUIApplication {
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), more: more)
        XCTAssertTrue(app.buttons["link.last"].waitForExistence(timeout: patience))
        app.buttons["link.last"].tap()
        XCTAssertTrue(readToTheMoves(app))
        table.play([#"{"event":{"kind":"end","text":"The road ends here.","then":"The Silent Mill"},"seat":"bren","seq":3}"#])
        XCTAssertTrue(reads(app, to: app.buttons["dock.turnPage"]))
        try table.begins(run: "mill", party: Tale.party, [Tale.telling(1), Tale.ask])
        XCTAssertFalse(app.buttons["dock.leave"].exists)
        XCTAssertFalse(app.staticTexts["The road ends here."].exists)
        return app
    }

    /// How many times the seat has sat down: the relay and the pictures connect to the same port.
    private func seats(at table: FakeTable) -> Int { table.heard.filter { $0.contains(#""type":"resume""#) }.count }

    private func turnsTheLastPage(_ app: XCUIApplication) {
        app.buttons["dock.turnPage"].tap()
        XCTAssertTrue(app.buttons["following.open"].waitForExistence(timeout: patience))
        XCTAssertTrue(app.staticTexts["The Silent Mill"].exists)
    }
}
