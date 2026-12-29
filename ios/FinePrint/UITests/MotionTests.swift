import XCTest

/// The app's own motion (design §8.1): the die on its tile, and the slider that sets how fast it all goes.
@MainActor
final class MotionTests: AppTestCase {
    /// Decision 55: the die is thrown over the page, the story goes on once it has stopped, and a tap clears it. The
    /// roll is a check out of a fight, as the table sends one: without `own`, and told by the Narrator after it.
    func testTheHerosOwnDieIsThrownAndATapClearsIt() throws {
        let roll =
            #"{"advantage":"normal","dice":[{"dice":"1d20","kept":9,"results":[9],"source":"d20"}],"id":"r7","kind":"skill_check","#
            + #""label":"a Perception check","outcome":"success","roller":"bren","total":14,"view":"player"}"#
        let line = "Bren rolls a Perception check: 1d20 (9) = 14, success."
        let event =
            #"{"seq":15,"event":{"event":{"kind":"roll","roll":\#(roll),"seq":15,"text":"\#(line)","visibility":{"scope":"public"}},"#
            + #""kind":"engine","names":{"bren":"Bren"},"roll":"r7","seq":15,"text":"\#(line)"}}"#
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
        XCTAssertTrue(settles { felt(app) == "die" }, felt(app))
        XCTAssertEqual(heard(app), "die win-steel", "the die, and with its last knock what it came to")
        // The tile is over the dock's bar, which takes no touches outside its own bounds.
        die.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(die.waitForNonExistence(timeout: patience))
    }

    /// Decisions 57 and 60: the main move is made and the dock has nothing to offer, so "End turn" fills with the
    /// accent, until the player turns that off in Settings.
    func testEndTurnLightsUpUntilThePlayerTurnsItOff() throws {
        let choices =
            #"[{"about":{"id":"end_turn"},"act":{"kind":"end_turn"},"label":"End turn","number":1},"#
            + #"{"about":{"id":"dash"},"act":{"decision":{"option_id":"dash"},"kind":"submit"},"label":"Dash","number":2}]"#
        let budget = #"{"action":0,"bonus_action":1,"movement_ft":30,"reaction":1,"speed_ft":30}"#
        let table = try FakeTable(
            party: Tale.party,
            Tale.told + [
                #"{"seq":15,"event":{"kind":"options","lines":[],"budget":\#(budget),"choices":\#(choices)}}"#,
                #"{"message":{"id":"a1","prompt":{"kind":"combat_turn"},"type":"ask"}}"#,
            ])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        let end = app.buttons["End turn"]
        // All of it is read, so the moves open by themselves; "Read on" shows only while the phone catches up.
        XCTAssertTrue(hittable(end))
        let made = app.staticTexts["dock.mainMade"]
        XCTAssertTrue(settles { accented(end) }, "the app starts with the light on")
        XCTAssertEqual(made.label, "Your main move this turn is made.")
        XCTAssertTrue(settles { felt(app) == "question" }, felt(app))
        keep(app, "End turn lights up")

        turns(app, "settings.lightEndTurn", to: "0")
        XCTAssertTrue(settles { inView(end) && !accented(end) }, "quiet, as it was")
        XCTAssertEqual(made.label, "Your main move this turn is made. You still have time for something small.")
        keep(app, "End turn quiet")
        // On comes last: it is what the app starts with.
        turns(app, "settings.lightEndTurn", to: "1")
        XCTAssertTrue(settles { inView(end) && accented(end) })
    }

    /// Settings, the switch, and back to the table.
    private func turns(_ app: XCUIApplication, _ name: String, to value: String) {
        app.buttons["table.settings"].tap()
        let toggle = app.switches[name]
        for _ in 0..<4 where !inView(toggle) { app.swipeUp() }
        // The row is the switch to the tests, and only its trailing end turns it.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertTrue(settles { toggle.value as? String == value }, "it says \(toggle.value ?? "nothing")")
        app.buttons["Done"].tap()
    }

    /// Whether a button is filled with the accent, an orange in light and dark, near its leading edge, where it
    /// has neither mark nor word. The glass and the paper behind it are all but grey.
    private func accented(_ button: XCUIElement) -> Bool {
        guard let picture = button.screenshot().image.cgImage,
            let spot = picture.cropping(to: CGRect(x: picture.width / 12, y: picture.height / 2, width: 1, height: 1)),
            let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return false }
        var pixel = [UInt8](repeating: 0, count: 4)
        let drawn = pixel.withUnsafeMutableBytes { bytes in
            let page = CGContext(
                data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            page?.draw(spot, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return page != nil
        }
        return drawn && Int(pixel[0]) - Int(pixel[2]) > 100
    }

    /// Decision 59: a wound is felt, a healing is not, and nothing is with the switch off.
    func testAWoundIsFeltAndTheSwitchSilencesIt() throws {
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = try sit(at: table)
        // The health line waits for the Narrator's words on a blow, or for the table's that none will come.
        table.play([Tale.health(15, 12), #"{"message":{"type":"unnarrated"}}"#])
        XCTAssertTrue(settles { felt(app) == "wound" }, felt(app))
        XCTAssertEqual(heard(app), "hurt")
        table.play([Tale.health(16, 15), Tale.telling(17)])
        XCTAssertTrue(app.staticTexts[Tale.line(17)].waitForExistence(timeout: patience))
        XCTAssertEqual(felt(app), "wound")
        turns(app, "settings.vibrate", to: "0")
        table.play([Tale.health(18, 9), Tale.telling(19)])
        XCTAssertTrue(app.staticTexts[Tale.line(19)].waitForExistence(timeout: patience))
        XCTAssertEqual(felt(app), "wound")
        // On comes last: it is what the app starts with.
        turns(app, "settings.vibrate", to: "1")
    }

    /// Decision 66: a tap on a sound plays it and sets it, and the one that is set plays again.
    func testASoundIsChosenByEar() throws {
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = try sit(at: table)
        app.buttons["table.settings"].tap()
        let (dice, knock) = (app.buttons["settings.turn-dice"], app.buttons["settings.turn-knock"])
        for _ in 0..<5 where !inView(app.buttons["settings.heal-sip"]) { app.swipeUp() }
        XCTAssertTrue(knock.isSelected, "the app starts with the knock")
        keep(app, "the group Sound")
        dice.tap()
        XCTAssertTrue(settles { dice.isSelected && !knock.isSelected })
        dice.tap()
        // The knock comes last: it is what the app starts with.
        knock.tap()
        XCTAssertTrue(settles { knock.isSelected })
        app.buttons["Done"].tap()
        XCTAssertTrue(settles { heard(app) == "turn-dice turn-dice turn-knock" }, heard(app))
        // The Narrator's pen writes as it is turned on (decision 67), up to four words: "Done" stops it.
        turns(app, "settings.pen", to: "1")
        XCTAssertTrue(settles { heard(app).contains("turn-knock pen") }, heard(app))
        turns(app, "settings.pen", to: "0")
    }

    /// Decision 65: the bass has a volume of its own. Let go, it plays its low note, and the things keep theirs.
    func testTheMusicHasItsOwnVolume() throws {
        let table = try FakeTable(party: Tale.party, Tale.told)
        defer { table.stop() }
        let app = try sit(at: table)
        let (effects, music) = (app.sliders["settings.effects"], app.sliders["settings.music"])
        func percent(_ slider: XCUIElement) -> Int { Int((slider.value as? String ?? "").filter(\.isNumber)) ?? -1 }
        func open() {
            app.buttons["table.settings"].tap()
            for _ in 0..<5 where !inView(music) { app.swipeUp() }
        }
        open()
        let things = percent(effects)
        XCTAssertGreaterThan(percent(music), 40)
        for _ in 0..<3 where percent(music) > 40 { music.adjust(toNormalizedSliderPosition: 0.2) }
        XCTAssertTrue(settles { (1...40).contains(percent(music)) }, "\(percent(music))")
        XCTAssertEqual(percent(effects), things)
        app.buttons["Done"].tap()
        XCTAssertTrue(settles { Set(heard(app).split(separator: " ")) == ["theme-end"] }, heard(app))
        open()
        XCTAssertTrue((1...40).contains(percent(music)), "it is kept: \(percent(music))")
        // About where the app starts, for the tests after this one.
        music.adjust(toNormalizedSliderPosition: 0.7)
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
