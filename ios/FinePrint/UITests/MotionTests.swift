import XCTest

/// The app's own motion (design §8.1): the die on its tile, and the slider that sets how fast it all goes.
@MainActor
final class MotionTests: AppTestCase {
    /// Decision 55: the die is thrown over the page, the story goes on once it has stopped, and a tap clears it.
    func testTheHerosOwnDieIsThrownAndATapClearsIt() throws {
        let roll =
            #"{"advantage":"normal","dice":[{"dice":"1d20","kept":9,"results":[9],"source":"d20"}],"id":"r7","kind":"check","#
            + #""label":"a Perception check","outcome":"success","roller":"bren","total":14,"view":"player"}"#
        let line = "Bren rolls a Perception check: 1d20 (9) = 14, success."
        let event =
            #"{"seq":15,"event":{"event":{"kind":"roll","roll":\#(roll),"seq":15,"text":"\#(line)","visibility":{"scope":"public"}},"#
            + #""kind":"engine","names":{"bren":"Bren"},"own":true,"roll":"r7","seq":15,"text":"\#(line)"}}"#
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), "-uitest-hold")
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.staticTexts["I knock."].waitForExistence(timeout: patience))
        table.play([event, Tale.telling(16)])
        let die = app.buttons["stage"]
        XCTAssertTrue(die.waitForExistence(timeout: patience))
        XCTAssertEqual(die.label, "9", "the engine's number, whatever the die is doing")
        keep(app, "the die on its tile")
        XCTAssertTrue(app.staticTexts[Tale.line(16)].waitForExistence(timeout: patience), "the die has stopped, and the story goes on")
        XCTAssertTrue(die.exists, "it still stands to be read")
        // The tile is over the dock's bar, which takes no touches outside its own bounds.
        die.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(die.waitForNonExistence(timeout: patience))
    }

    /// Decision 62: four stops, and the app starts at "fast".
    func testTheAnimationSpeedIsChosenInSettings() throws {
        let table = try FakeTable(party: Tale.party, [Tale.saying(1, "I knock.")])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.buttons["table.settings"].waitForExistence(timeout: patience))
        app.buttons["table.settings"].tap()
        let slider = app.sliders["settings.animation"]
        for _ in 0..<3 where !inView(slider) { app.swipeUp() }
        // "fast" comes last: it is what the app starts with.
        for (place, speed) in [(0, "slow"), (1, "at once"), (2.0 / 3, "fast")] {
            for _ in 0..<3 where slider.value as? String != speed { slider.adjust(toNormalizedSliderPosition: place) }
            XCTAssertTrue(settles { slider.value as? String == speed }, "\(speed), and it says \(slider.value ?? "nothing")")
        }
        keep(app, "settings in the game")
    }
}
