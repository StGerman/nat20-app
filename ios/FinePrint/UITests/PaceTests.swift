import XCTest

/// The story at the reader's pace (decision 41): the page waits at the first line not read, and the
/// player's turn never covers one.
@MainActor
final class PaceTests: XCTestCase {
    /// The story is written out a paragraph at a time, a tap finishes one, and his turn opens after the last
    /// word (decision 46).
    func testTheStoryIsWrittenOut() throws {
        let table = try FakeTable(party: Tale.party, [Tale.saying(1, "I knock.")])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), speed: 120)
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.staticTexts["I knock."].waitForExistence(timeout: patience))
        // Neither ends by itself while the test looks at it: 35 seconds and 23 at this speed. On a slow machine
        // 25 went by before the first tap, and a tap that comes too late finishes the second one.
        table.play([Tale.paragraph(2, times: 3), Tale.paragraph(3, times: 2), Tale.ask])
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
        XCTAssertTrue(app.staticTexts["I knock."].waitForExistence(timeout: patience))
        table.play((15...19).map(Tale.telling) + [Tale.ask])
        // Three seconds each. On a small phone the last waits under the page; on a large one all of them fit.
        let next = NSPredicate(format: "identifier IN %@", ["dock.readOn", "dock.yourTurn", "dock.whole"])
        XCTAssertTrue(
            app.descendants(matching: .any).matching(next).firstMatch.waitForExistence(timeout: patience),
            "the page is written full\n\(app.debugDescription)")
        XCTAssertTrue(hittable(line(18, in: app)))
        XCTAssertTrue(readToTheMoves(app), "his turn, after the last word")
        XCTAssertTrue(hittable(line(19, in: app)))
        keep(app, "written to the end")
    }

    func testTheTextSpeedIsChosenInSettings() throws {
        let table = try FakeTable(party: Tale.party, [Tale.saying(1, "I knock.")])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), speed: nil)
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.buttons["table.settings"].waitForExistence(timeout: patience))
        app.buttons["table.settings"].tap()
        let slider = app.sliders["settings.speed"]
        for _ in 0..<3 where !inView(slider) { app.swipeUp() }
        // The middle comes last: it is the speed the app starts with.
        for (place, speed) in [(0, "120 words a minute"), (1, "at once"), (0.5, "360 words a minute")] {
            // The drag is a best effort, and falls short on a slow machine: the test is of what each stop says.
            for _ in 0..<3 where slider.value as? String != speed { slider.adjust(toNormalizedSliderPosition: place) }
            XCTAssertTrue(settles { slider.value as? String == speed }, "\(speed), and it says \(slider.value ?? "nothing")")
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
        XCTAssertTrue(readOn.waitForExistence(timeout: patience))
        XCTAssertEqual(readOn.label, "Read on")
        XCTAssertTrue(hittable(own), "the first line since his answer stands at the top")
        let bar = app.buttons["table.leave"].frame.maxY
        XCTAssertTrue(settles { (bar..<bar + 60).contains(own.frame.minY) }, "at the top: \(own.frame), the bar ends at \(bar)")
        keep(app, "the page waits")
        let stood = resting(own).minY
        table.play((25...26).map(Tale.telling))
        sleep(1)
        XCTAssertEqual(own.frame.minY, stood, accuracy: 1, "and nothing told after moves it")
        // The tap brings the first line that was not whole on the page to its top.
        // The page ends 8 over the dock, and the health line stands 12 under the dock's edge.
        let dock = app.buttons["dock.hero"].frame.minY - 20
        let next = try XCTUnwrap((15...26).first { !line($0, in: app).exists || line($0, in: app).frame.maxY > dock })
        XCTAssertGreaterThan(next, 15)
        readOn.tap()
        let first = line(next, in: app)
        XCTAssertTrue(hittable(first))
        XCTAssertTrue(settles { (bar..<bar + 40).contains(first.frame.minY) }, "at the top: \(first.frame), the bar ends at \(bar)")
        keep(app, "the next page")
        for _ in 0..<9 where readOn.exists { readOn.tap(); sleep(1) }
        XCTAssertTrue(readOn.waitForNonExistence(timeout: patience))
        XCTAssertTrue(hittable(line(26, in: app)), "the last line, with nothing under it")
        keep(app, "read to the end")
    }

    func testHisTurnNeverCoversWhatHeHasNotRead() throws {
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = try sit(at: table)
        // One line fits over the whole dock: it opens by itself.
        table.play([Tale.telling(15), Tale.ask])
        XCTAssertTrue(app.otherElements["dock.whole"].waitForExistence(timeout: patience))
        XCTAssertTrue(hittable(line(15, in: app)))
        keep(app, "his turn opens by itself")
        // A page and more of them does not.
        table.play([Tale.saying(16, "I wait.")] + (17...23).map(Tale.telling) + [Tale.ask.replacingOccurrences(of: "a1", with: "a2")])
        XCTAssertTrue(app.buttons["dock.readOn"].waitForExistence(timeout: patience))
        XCTAssertFalse(app.otherElements["dock.whole"].exists)
        XCTAssertTrue(hittable(app.staticTexts["I wait."]))
        XCTAssertTrue(readToTheMoves(app))
        XCTAssertTrue(app.textFields["dock.field"].exists || app.textViews["dock.field"].exists)
        XCTAssertTrue(hittable(line(23, in: app)), "the last line stands over the dock")
        keep(app, "his turn, opened")
    }

    /// While he types, the dock is the field and nothing else, and the arrow stands inside it at the last line
    /// (decision 48): one line of words takes one line of the page. Measured on the field and the arrow: on
    /// iOS 27.1 and 27.2 the frame of `dock.whole` keeps a wrong height once the dock has folded.
    func testTheArrowStandsInsideTheField() throws {
        let table = try FakeTable(party: Tale.party, Tale.told + [Tale.ask])
        defer { table.stop() }
        let app = try sit(at: table)
        XCTAssertTrue(readToTheMoves(app))
        let field = app.descendants(matching: .any)["dock.field"]
        let send = app.buttons["dock.send"]
        XCTAssertFalse(send.exists, "nothing to send yet")
        let line = field.frame.height
        field.tap()
        XCTAssertTrue(app.buttons["dock.hero"].waitForNonExistence(timeout: patience), "the field is alone in the dock")
        field.typeText("Fine, let us go and find")
        XCTAssertTrue(send.waitForExistence(timeout: patience))
        XCTAssertEqual(send.label, "Send")
        XCTAssertEqual(field.frame.height, line, accuracy: 1, "one line")
        standsAtTheLastLine(send, of: field, line: line, in: app)
        keep(app, "typing, one line")
        field.typeText(" the girl. But first I ask Bertil when he saw her last, and who was with her.")
        XCTAssertTrue(settles { field.frame.height > line * 2.5 }, "the field grows with the words: \(field.frame), a line is \(line)")
        standsAtTheLastLine(send, of: field, line: line, in: app)
        keep(app, "typing, three lines")
        send.tap()
        XCTAssertTrue(send.waitForNonExistence(timeout: patience), "sent, and the field is empty")
    }

    /// The hero's portrait stands beside the empty field, and the first letter sends it off (decision 50).
    func testTheHeroStandsBesideTheEmptyField() throws {
        let table = try FakeTable(party: Tale.party, Tale.told + [Tale.ask])
        defer { table.stop() }
        let app = try sit(at: table)
        XCTAssertTrue(readToTheMoves(app))
        let field = app.descendants(matching: .any)["dock.field"]
        let (portrait, health) = (app.buttons["dock.portrait"], app.buttons["dock.hero"])
        for typing in [false, true] {
            if typing { field.tap() }
            // 17 of 20: the health line stands, and folds while he types.
            XCTAssertTrue(typing ? health.waitForNonExistence(timeout: patience) : health.exists)
            XCTAssertTrue(portrait.exists)
            XCTAssertGreaterThanOrEqual(min(portrait.frame.width, portrait.frame.height), 44)
            XCTAssertGreaterThanOrEqual(portrait.frame.minX, field.frame.maxX, "beside the field, never in it")
            XCTAssertLessThanOrEqual(portrait.frame.maxX, app.frame.maxX - 12)
            keep(app, typing ? "the empty field, typing" : "the empty field")
        }
        field.typeText("I")
        XCTAssertTrue(app.buttons["dock.send"].waitForExistence(timeout: patience))
        XCTAssertFalse(portrait.exists, "one or the other, never both")
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertTrue(portrait.waitForExistence(timeout: patience), "and the hero is back")
        portrait.tap()
        XCTAssertTrue(app.scrollViews["overlay.hero"].waitForExistence(timeout: patience))
        keep(app, "sheet from the portrait, typing")
    }

    /// Words the table would not take are in the field again, to change or to send.
    func testRefusedWordsComeBack() throws {
        let table = try FakeTable(party: Tale.party, Tale.told + [Tale.ask])
        defer { table.stop() }
        let app = try sit(at: table)
        XCTAssertTrue(readToTheMoves(app))
        let field = app.descendants(matching: .any)["dock.field"]
        field.tap()
        field.typeText("I knock twice")
        app.buttons["dock.send"].tap()
        XCTAssertTrue(app.buttons["dock.send"].waitForNonExistence(timeout: patience), "sent")
        table.play([#"{"message":{"type":"refused","why":"Not now."}}"#])
        XCTAssertTrue(app.buttons["dock.send"].waitForExistence(timeout: patience), "there are words to send")
        XCTAssertEqual(field.value as? String, "I knock twice")
        keep(app, "refused, the words are back")
    }

    /// The arrow's square is as high as one line of the dock, 44 to 50, its middle on the last line's, and its
    /// right side is the dock's, 12 from the page's edge.
    private func standsAtTheLastLine(_ send: XCUIElement, of field: XCUIElement, line: CGFloat, in app: XCUIApplication) {
        XCTAssertTrue(settles { abs(send.frame.midY - (field.frame.maxY - line / 2)) <= 1 }, "the arrow keeps to the last line")
        let (arrow, words) = (send.frame, field.frame)
        XCTAssertGreaterThanOrEqual(min(arrow.width, arrow.height), 44)
        XCTAssertLessThanOrEqual(arrow.height, 50, "one line")
        XCTAssertEqual(arrow.maxX, app.frame.maxX - 12, accuracy: 1, "at the right edge")
        XCTAssertLessThanOrEqual(words.maxX, arrow.minX, "and never over the words")
    }

    /// A line that lands never moves the page of a player who scrolled back to read; at the foot the
    /// story follows the lines, and the player's own answer returns to it.
    func testANewLineLeavesTheReaderWhereTheyAre() throws {
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = try sit(at: table)
        XCTAssertTrue(scrollsBack(app, off: app.staticTexts["I knock."]))
        let reading = try XCTUnwrap((1...12).map { line($0, in: app) }.first(where: inView))
        let (words, stood) = (reading.label, resting(reading).minY)
        table.play((15...17).map(Tale.telling))
        let readOn = app.buttons["dock.readOn"]
        XCTAssertTrue(readOn.waitForExistence(timeout: patience))
        XCTAssertEqual(app.staticTexts[words].frame.minY, stood, accuracy: 2, "the page moved under the reader")
        keep(app, "lines landed under a reader")
        // "Read on" leads to the first of them, and the story follows again.
        readOn.tap()
        XCTAssertTrue(hittable(line(15, in: app)))
        XCTAssertTrue(readOn.waitForNonExistence(timeout: patience))
        XCTAssertTrue(hittable(line(17, in: app)))
        // Scrolled back once more, the player's own words lead to the foot.
        XCTAssertTrue(scrollsBack(app, off: line(17, in: app)))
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
        let came = line(15, in: app).waitForExistence(timeout: 12)
        if !came {
            keep(app, "LOST")
            print("LOST TREE\n\(app.debugDescription)\nEND TREE")
            app.swipeUp(velocity: .slow)
            print("LOST AFTER A SWIPE", line(15, in: app).exists, (15...24).filter { line($0, in: app).exists })
            keep(app, "LOST, after a swipe")
        }
        XCTAssertTrue(came, "the first line told meanwhile")
        XCTAssertTrue(app.buttons["dock.readOn"].waitForExistence(timeout: patience))
        XCTAssertFalse(inView(line(24, in: app)))
        keep(app, "back from People")
    }
}
