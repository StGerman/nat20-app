import XCTest

/// The suggested moves in the dock (design §7.1, decisions 49 and 53).
@MainActor
final class SuggestTests: AppTestCase {
    func testASuggestedLineFillsTheField() throws {
        let table = try FakeTable(party: Tale.party, Tale.told + [Tale.ask, #"{"message":{"type":"suggest","state":"waiting"}}"#])
        defer { table.stop() }
        let app = try sit(at: table)
        XCTAssertTrue(readToTheMoves(app))
        let field = app.descendants(matching: .any)["dock.field"]
        let (first, second) = (app.buttons["dock.suggested.1"], app.buttons["dock.suggested.2"])
        XCTAssertFalse(first.exists, "bars hold their places, with nothing to tap")
        keep(app, "bars")
        let stood = field.frame.minY
        let rows = #"["Look over the cart's broken wheel","Ask Bertil who drove it last","Follow the wheel marks to the ford"]"#
        table.play([#"{"message":{"type":"suggest","state":"rows","rows":\#(rows)}}"#])
        XCTAssertTrue(first.waitForExistence(timeout: patience))
        XCTAssertEqual(field.frame.minY, stood, accuracy: 1, "the field never moves")
        keep(app, "three lines")
        first.tap()
        XCTAssertTrue(settles { field.value as? String == "Look over the cart's broken wheel" })
        XCTAssertFalse(app.keyboards.firstMatch.exists, "the keyboard stays down")
        XCTAssertTrue(app.buttons["dock.send"].waitForExistence(timeout: patience), "nothing is sent yet")
        second.tap()
        XCTAssertTrue(settles { field.value as? String == "Ask Bertil who drove it last" }, "another line replaces it")
        keep(app, "a line in the field")
        field.tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: patience), "they fold while he types")
        app.buttons["dock.send"].tap()
        XCTAssertTrue(app.buttons["dock.send"].waitForNonExistence(timeout: patience), "sent")
    }
}
