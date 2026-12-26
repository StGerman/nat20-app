import XCTest

/// The story at the reader's pace (decision 41): the page waits at the first line not read, and the
/// player's turn never covers one.
@MainActor
final class PaceTests: XCTestCase {
    private func sit(at table: FakeTable) throws -> XCUIApplication {
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.staticTexts["I knock."].waitForExistence(timeout: 10))
        return app
    }

    /// The story is written out a paragraph at a time, a tap finishes one, and his turn opens after the last
    /// word (decision 46).
    func testTheStoryIsWrittenOut() throws {
        let table = try FakeTable(party: Tale.party, [Tale.saying(1, "I knock.")])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), speed: 120)
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.staticTexts["I knock."].waitForExistence(timeout: 10))
        // Over twenty seconds each at this speed: neither ends by itself while the test looks at it.
        table.play([Tale.paragraph(2), Tale.paragraph(3), Tale.ask])
        let (first, second) = (paragraph(2, in: app), paragraph(3, in: app))
        XCTAssertTrue(hittable(first))
        XCTAssertFalse(second.exists, "the next paragraph waits its turn")
        XCTAssertFalse(app.otherElements["dock.whole"].exists)
        keep(app, "a paragraph being written")
        first.tap()
        XCTAssertTrue(hittable(second), "a tap finishes the paragraph")
        XCTAssertFalse(app.otherElements["dock.whole"].exists)
        keep(app, "the next paragraph")
        second.tap()
        // The moves may not fit under what is told: then his turn is a line in the dock.
        XCTAssertTrue(readToTheMoves(app), "his turn, after the last word")
        keep(app, "all of it is written")
    }

    /// Paragraphs that come all at once are written one after another with nobody touching the page, down to
    /// the last one and his turn.
    func testTheStoryNeverStopsShort() throws {
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), speed: 480)
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.staticTexts["I knock."].waitForExistence(timeout: 10))
        table.play((15...19).map(Tale.telling) + [Tale.ask])
        // Three seconds each. On a small phone the last waits under the page; on a large one all of them fit.
        let next = NSPredicate(format: "identifier IN %@", ["dock.readOn", "dock.yourTurn", "dock.whole"])
        XCTAssertTrue(
            app.descendants(matching: .any).matching(next).firstMatch.waitForExistence(timeout: 30),
            "the page is written full\n\(app.debugDescription)")
        XCTAssertTrue(line(18, in: app).isHittable)
        XCTAssertTrue(readToTheMoves(app), "his turn, after the last word")
        XCTAssertTrue(hittable(line(19, in: app)))
        keep(app, "written to the end")
    }

    func testTheTextSpeedIsChosenInSettings() throws {
        let table = try FakeTable(party: Tale.party, [Tale.saying(1, "I knock.")])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), speed: nil)
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.buttons["table.settings"].waitForExistence(timeout: 10))
        app.buttons["table.settings"].tap()
        let slider = app.sliders["settings.speed"]
        for _ in 0..<3 where !(slider.exists && slider.isHittable) { app.swipeUp() }
        // The middle comes last: it is the speed the app starts with.
        for (place, speed) in [(0, "120 words a minute"), (1, "at once"), (0.5, "360 words a minute")] {
            // The drag is a best effort, and falls short on a slow machine: the test is of what each stop says.
            for _ in 0..<3 where slider.value as? String != speed { slider.adjust(toNormalizedSliderPosition: place) }
            XCTAssertEqual(slider.value as? String, speed)
        }
        keep(app, "settings text speed")
    }

    /// A paragraph by its first line: a query takes no more than 128 letters.
    private func paragraph(_ number: Int, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", Tale.line(number))).firstMatch
    }

    private func line(_ number: Int, in app: XCUIApplication) -> XCUIElement { app.staticTexts[Tale.line(number)] }

    func testThePageWaitsForTheReader() throws {
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = try sit(at: table)
        let (own, readOn) = (app.staticTexts["I knock."], app.buttons["dock.readOn"])
        XCTAssertFalse(readOn.exists, "his own words are the last, and nothing waits")
        // A fight's round, told at once: far more than a page.
        table.play((15...24).map(Tale.telling))
        XCTAssertTrue(readOn.waitForExistence(timeout: 5))
        XCTAssertEqual(readOn.label, "Read on")
        XCTAssertTrue(hittable(own), "the first line since his answer stands at the top")
        let bar = app.buttons["table.leave"].frame.maxY
        XCTAssertGreaterThanOrEqual(own.frame.minY, bar)
        XCTAssertLessThan(own.frame.minY, bar + 60)
        keep(app, "the page waits")
        let stood = own.frame.minY
        table.play((25...26).map(Tale.telling))
        sleep(1)
        XCTAssertEqual(own.frame.minY, stood, accuracy: 1, "and nothing told after moves it")
        // The tap brings the first line that was not whole on the page to its top.
        // The page ends 8 over the dock, and the health line stands 12 under the dock's edge.
        let dock = app.buttons["dock.hero"].frame.minY - 20
        let next = try XCTUnwrap((15...26).first { !line($0, in: app).exists || line($0, in: app).frame.maxY > dock })
        XCTAssertGreaterThan(next, 15)
        readOn.tap()
        XCTAssertTrue(hittable(line(next, in: app)))
        sleep(1)
        XCTAssertGreaterThanOrEqual(line(next, in: app).frame.minY, bar)
        XCTAssertLessThan(line(next, in: app).frame.minY, bar + 40)
        keep(app, "the next page")
        for _ in 0..<9 where readOn.exists { readOn.tap(); sleep(1) }
        XCTAssertFalse(readOn.exists)
        XCTAssertTrue(line(26, in: app).isHittable, "the last line, with nothing under it")
        keep(app, "read to the end")
    }

    func testHisTurnNeverCoversWhatHeHasNotRead() throws {
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = try sit(at: table)
        // One line fits over the whole dock: it opens by itself.
        table.play([Tale.telling(15), Tale.ask])
        XCTAssertTrue(app.otherElements["dock.whole"].waitForExistence(timeout: 5))
        XCTAssertTrue(line(15, in: app).isHittable)
        keep(app, "his turn opens by itself")
        // A page and more of them does not.
        table.play([Tale.saying(16, "I wait.")] + (17...23).map(Tale.telling) + [Tale.ask.replacingOccurrences(of: "a1", with: "a2")])
        XCTAssertTrue(app.buttons["dock.readOn"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.otherElements["dock.whole"].exists)
        XCTAssertTrue(app.staticTexts["I wait."].isHittable)
        XCTAssertTrue(readToTheMoves(app))
        XCTAssertTrue(app.textFields["dock.field"].exists || app.textViews["dock.field"].exists)
        XCTAssertTrue(hittable(line(23, in: app)), "the last line stands over the dock")
        keep(app, "his turn, opened")
    }

    /// While he types, the dock is the field and nothing else, and the arrow stands inside it at the last line
    /// (decision 48): one line of words takes one line of the page.
    func testTheArrowStandsInsideTheField() throws {
        let table = try FakeTable(party: Tale.party, Tale.told + [Tale.ask])
        defer { table.stop() }
        let app = try sit(at: table)
        XCTAssertTrue(readToTheMoves(app))
        let dock = app.otherElements["dock.whole"]
        let field = app.descendants(matching: .any)["dock.field"]
        let send = app.buttons["dock.send"]
        XCTAssertFalse(send.exists, "nothing to send yet")
        field.tap()
        field.typeText("Fine, let us go and find")
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        XCTAssertEqual(send.label, "Send")
        XCTAssertLessThanOrEqual(dock.frame.height, 50, "one line")
        XCTAssertGreaterThanOrEqual(min(send.frame.width, send.frame.height), 44)
        keep(app, "typing, one line")
        field.typeText(" the girl. But first I ask Bertil when he saw her last, and who was with her.")
        XCTAssertGreaterThan(dock.frame.height, 80, "the field grows with the words")
        XCTAssertEqual(send.frame.maxY, dock.frame.maxY, accuracy: 1, "the arrow keeps to the last line")
        XCTAssertEqual(send.frame.maxX, dock.frame.maxX, accuracy: 1)
        keep(app, "typing, three lines")
        send.tap()
        XCTAssertTrue(send.waitForNonExistence(timeout: 5), "sent, and the field is empty")
    }

    /// A line that lands never moves the page of a player who scrolled back to read; at the foot the
    /// story follows the lines, and the player's own answer returns to it.
    func testANewLineLeavesTheReaderWhereTheyAre() throws {
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = try sit(at: table)
        app.swipeDown()
        let reading = try XCTUnwrap((1...12).map { line($0, in: app) }.first { $0.exists && $0.isHittable })
        let (words, stood) = (reading.label, reading.frame.minY)
        table.play((15...17).map(Tale.telling))
        let readOn = app.buttons["dock.readOn"]
        XCTAssertTrue(readOn.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts[words].frame.minY, stood, accuracy: 2, "the page moved under the reader")
        keep(app, "lines landed under a reader")
        // "Read on" leads to the first of them, and the story follows again.
        readOn.tap()
        XCTAssertTrue(hittable(line(15, in: app)))
        XCTAssertTrue(readOn.waitForNonExistence(timeout: 5))
        XCTAssertTrue(line(17, in: app).isHittable)
        // Scrolled back once more, the player's own words lead to the foot.
        app.swipeDown()
        table.play([Tale.saying(18, "I knock again.")])
        XCTAssertTrue(hittable(app.staticTexts["I knock again."]))
    }

    /// People takes the story's place on the screen: it opens again where the reader was.
    func testTheStoryComesBackWhereItWaited() throws {
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = try sit(at: table)
        app.buttons["bar.users"].tap()
        table.play((15...24).map(Tale.telling))
        app.buttons["bar.book-open"].tap()
        XCTAssertTrue(hittable(line(15, in: app)), "the first line told meanwhile")
        XCTAssertTrue(app.buttons["dock.readOn"].waitForExistence(timeout: 5))
        XCTAssertFalse(line(24, in: app).isHittable)
        keep(app, "back from People")
    }
}
