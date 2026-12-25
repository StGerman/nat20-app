import XCTest

/// A fight at the table, against a fake table playing the Mill's yard.
@MainActor
final class FightTests: XCTestCase {
    /// Decision 42: the story stops as the fight opens, whatever the table has sent since, on every page,
    /// and goes on from the reader's tap.
    func testAFightWaitsUntilTheReaderGoesIn() throws {
        // Up to the first told blow.
        let table = try FakeTable(tape: "yard", upTo: 26)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        let enter = app.buttons["dock.enterFight"]
        let readOn = app.buttons["dock.readOn"]
        for _ in 0..<12 where !enter.waitForExistence(timeout: 1) { if readOn.exists { readOn.tap() } }
        XCTAssertEqual(enter.label, "Into the fight")
        XCTAssertTrue(app.staticTexts["Against you"].isHittable)
        XCTAssertTrue(app.staticTexts["Goblin 4 goes first."].isHittable, "the whole block is in view")
        let blow = app.staticTexts["Steel and teeth flash in the yard."]
        XCTAssertFalse(blow.exists, "nothing of the fight is told yet")
        keep(app, "the stop before a fight")
        app.buttons["bar.map"].tap()
        XCTAssertTrue(enter.isHittable)
        enter.tap()
        XCTAssertTrue(blow.waitForExistence(timeout: 5))
        XCTAssertTrue(enter.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Against you"].exists, "the block stays in the story")
        keep(app, "the fight has begun")
    }
}
