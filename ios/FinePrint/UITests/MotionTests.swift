import XCTest

/// The app's own motion (design §8.1): the die on its tile, and the slider that sets how fast it all goes.
@MainActor
final class MotionTests: AppTestCase {
    /// Decision 55: the die is thrown over the page, clears by itself, and the hero's own line follows it.
    func testTheHerosOwnDieIsThrownAndGivesWayToItsLine() throws {
        let roll =
            #"{"advantage":"normal","dice":[{"dice":"1d20","kept":9,"results":[9],"source":"d20"}],"id":"r7","kind":"check","#
            + #""label":"a Perception check","outcome":"success","roller":"bren","total":14,"view":"player"}"#
        let line = "Bren rolls a Perception check: 1d20 (9) = 14, success."
        let event =
            #"{"seq":15,"event":{"event":{"kind":"roll","roll":\#(roll),"seq":15,"text":"\#(line)","visibility":{"scope":"public"}},"#
            + #""kind":"engine","names":{"bren":"Bren"},"own":true,"roll":"r7","seq":15,"text":"\#(line)"}}"#
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), "-animationSpeed", "slow")
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.staticTexts["I knock."].waitForExistence(timeout: patience))
        table.play([event, Tale.telling(16)])
        let die = app.buttons["stage"]
        XCTAssertTrue(die.waitForExistence(timeout: patience))
        XCTAssertEqual(die.label, "9", "the engine's number, whatever the die is doing")
        keep(app, "the die on its tile")
        XCTAssertTrue(die.waitForNonExistence(timeout: patience))
        XCTAssertTrue(app.staticTexts[Tale.line(16)].waitForExistence(timeout: patience), "the story goes on after it")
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
