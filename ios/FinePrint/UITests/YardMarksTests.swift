import XCTest

/// What is heard or seen in the yard, on Who's where (design §7.3, decision 68), from the table's own tape.
@MainActor
final class YardMarksTests: AppTestCase {
    /// A hare's squeal by the woodpile: two wolves ran to it, the third looks that way, and VoiceOver
    /// says as much as the picture does.
    func testASquealShowsWhoMindsItAndWhoRan() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "marks-tape", withExtension: "jsonl"))
        let tape = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
        let ask = try XCTUnwrap(tape.last)
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = appearance
            // Up to the beat in which the wolves have run, then the question that lets it show.
            let table = try FakeTable(party: ["bren": "Bren", "kit": "Kit"], tape.prefix(3) + [ask])
            defer { table.stop() }
            let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
            app.buttons["link.last"].tap()
            XCTAssertTrue(readToTheMoves(app))
            app.buttons["bar.land-plot"].tap()
            let squeal = app.descendants(matching: .any)["where.mark.squeal"]
            XCTAssertTrue(squeal.waitForExistence(timeout: patience))
            XCTAssertEqual(squeal.label, "Heard here: a hare's squeal")
            let values = ["Wolf 1", "Wolf 3"].map { name in
                let wolf = NSPredicate(format: "label BEGINSWITH[c] %@", name)
                return app.descendants(matching: .any).matching(wolf).firstMatch.value as? String ?? ""
            }
            XCTAssertTrue(values[0].hasPrefix("looking toward: a hare's squeal, close to it"), values[0])
            XCTAssertTrue(values[1].hasPrefix("looking toward: a hare's squeal, "), values[1])
            XCTAssertFalse(values[1].contains("close to it"), values[1])
            keep(app, "a squeal in the yard, \(appearance == .dark ? "dark" : "light")")
            app.terminate()
        }
        XCUIDevice.shared.appearance = .light
    }
}
