import XCTest

/// Who is away, who magic made larger or smaller, who is inside another, and what slime has worn (nat20-table
/// CON-163, the canvas page Gone and changed), from the table's own tape.
@MainActor
final class GoneAndChangedTests: AppTestCase {
    /// The spider has no place, only its line over the map; Kit's face lies on the cube's; and VoiceOver hears
    /// the same words the map shows.
    func testWhoIsAwayIsALineAndWhoIsChangedSaysSo() throws {
        for appearance in ["light", "dark"] {
            let (table, app) = try open(1, appearance)
            defer { table.stop() }
            app.buttons["bar.land-plot"].tap()
            let away = app.descendants(matching: .any)["where.away.phase_spider"]
            XCTAssertTrue(away.waitForExistence(timeout: patience))
            XCTAssertEqual(away.label, "Phase spider vanished, may come back")
            let yard = app.scrollViews["where.yard"]
            for (name, word) in [("Torva", "twice the size"), ("Kit", "inside the cube"), ("Wolf", "half the size")] {
                let one = app.descendants(matching: .any)
                    .matching(NSPredicate(format: "label BEGINSWITH[c] %@ AND label ENDSWITH[c] %@", name, word)).firstMatch
                XCTAssertTrue(one.exists, "\(name), \(word)")
                // The map opens on the player: Kit, the cube and the wolf stand past its right edge.
                // A short drag with a stop: a swipe flies past them, and at the map's end it turns the page.
                for _ in 0..<4 where !inView(one) {
                    yard.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.65)).press(
                        forDuration: 0.05, thenDragTo: yard.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.65)),
                        withVelocity: .slow, thenHoldForDuration: 0.3)
                }
                XCTAssertTrue(inView(one), name)
                keep(app, "\(name) \(word), \(appearance)")
            }
            app.terminate()
        }
    }

    /// The closed row says that a thing is damaged, the open one says what that means.
    func testADamagedThingSaysSoBeforeItIsOpened() throws {
        for appearance in ["light", "dark"] {
            let (table, app) = try open(3, appearance)
            defer { table.stop() }
            app.buttons["dock.portrait"].tap()
            let sheet = app.scrollViews["overlay.hero"]
            XCTAssertTrue(sheet.waitForExistence(timeout: patience))
            let sword = sheet.buttons.matching(identifier: "bag.thing").matching(NSPredicate(format: "label CONTAINS %@", "Longsword"))
                .firstMatch
            for _ in 0..<6 where !inView(sword) { sheet.swipeUp(velocity: .slow) }
            XCTAssertTrue(sword.label.contains("damaged"), sword.label)
            keep(app, "a damaged sword in its row, \(appearance)")
            sword.tap()
            keep(app, "a damaged sword, \(appearance)")
            app.terminate()
        }
    }

    /// The app at a table that has played this many of the tape's events and waits for the player.
    private func open(_ events: Int, _ appearance: String) throws -> (FakeTable, XCUIApplication) {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "changed-tape", withExtension: "jsonl"))
        let tape = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
        let table = try FakeTable(
            party: ["bren": "Bren", "kit": "Kit", "torva": "Torva"], tape.prefix(events) + [try XCTUnwrap(tape.last)])
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), "-appearance", appearance)
        app.buttons["link.last"].tap()
        XCTAssertTrue(readToTheMoves(app))
        return (table, app)
    }
}
