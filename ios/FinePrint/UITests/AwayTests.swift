import XCTest

/// A table reached from any network: the app dials it through its relay while in front, lets it go in the
/// background, and dials again when the player is back. The table itself never answers here.
@MainActor
final class AwayTests: AppTestCase {
    func testTheLineIsLetGoInTheBackgroundAndDialledAgain() throws {
        let relay = try FakeRelay()
        defer { relay.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try relay.start())
        XCTAssertTrue(app.buttons["link.last"].waitForExistence(timeout: patience))
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.buttons["table.leave"].waitForExistence(timeout: patience))
        wait(20, "the line is dialled") { relay.open > 0 }

        XCUIDevice.shared.press(.home)
        wait(20, "the line is let go") { relay.open == 0 }

        let before = relay.dialled
        app.activate()
        wait(20, "the line is dialled again") { relay.dialled > before }
    }

    private func wait(_ seconds: TimeInterval, _ what: String, until done: @escaping @Sendable () -> Bool) {
        let met = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in done() }, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [met], timeout: seconds), .completed, what)
    }
}
