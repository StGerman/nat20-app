import XCTest

/// What each power does, on «Лист» and at the moves (table CHR-33).
@MainActor
final class PowersTests: AppTestCase {
    /// Kit's spells and features stand under his things, each opening in place to what it does.
    func testASpellOnTheSheetOpensToWhatItDoes() throws {
        let table = try FakeTable(tape: "powers-ru", upTo: 5)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(readToTheMoves(app))
        app.buttons["dock.portrait"].tap()
        let sheet = app.scrollViews["overlay.hero"]
        XCTAssertTrue(sheet.waitForExistence(timeout: patience))
        let bless = sheet.buttons.matching(identifier: "sheet.power").matching(NSPredicate(format: "label BEGINSWITH %@", "Благословение"))
            .firstMatch
        for _ in 0..<6 where !inView(bless) { sheet.swipeUp(velocity: .slow) }
        XCTAssertEqual(sheet.buttons.matching(identifier: "sheet.power").count, 15)
        bless.tap()
        let line = sheet.staticTexts["До трёх союзников бьют вернее и легче стряхивают чужие чары, пока идёт бой."]
        XCTAssertTrue(line.waitForExistence(timeout: patience))
        keep(app, "a spell open on the sheet")
    }

    /// Every move in a fight says under its name what it does.
    func testEachMoveSaysWhatItDoes() throws {
        let table = try FakeTable(tape: "yard", upTo: 96)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        let enter = app.buttons["dock.enterFight"]
        XCTAssertTrue(reads(app, to: enter))
        enter.tap()
        XCTAssertTrue(readToTheMoves(app))
        app.buttons["What else"].tap()
        XCTAssertTrue(app.scrollViews["overlay.moves"].waitForExistence(timeout: patience))
        let dodge = app.scrollViews["overlay.moves"].buttons.matching(
            NSPredicate(format: "label CONTAINS %@", "attacks against you have Disadvantage"))
        XCTAssertTrue(dodge.firstMatch.waitForExistence(timeout: patience))
        keep(app, "all moves, each with what it does")
    }
}
