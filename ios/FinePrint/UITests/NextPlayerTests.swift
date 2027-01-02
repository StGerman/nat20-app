import XCTest

/// A sign-in that ended by itself at a table, and who signs in after it: the same player goes on, and another does
/// not go on with the last one's story in the cloud.
@MainActor
final class NextPlayerTests: AppTestCase {
    func testTheSamePlayerGoesOnWithTheirStory() throws {
        try atACloudTable(next: .ann) { app, table, _ in
            let before = hellos(table)
            signIn(app).tap()
            XCTAssertTrue(settles { hellos(table) > before }, "the table gets its calls answered again")
            XCTAssertTrue(app.buttons["table.leave"].exists)
        }
    }

    func testAnotherPlayerLeavesTheLastOnesStory() throws {
        try atACloudTable(next: .ben) { app, table, lobby in
            let before = hellos(table)
            signIn(app).tap()
            XCTAssertTrue(app.buttons["new.begin"].waitForExistence(timeout: patience), "a player with no story yet")
            XCTAssertFalse(app.buttons["table.leave"].exists)
            XCTAssertFalse(app.buttons["stories.continue"].exists, "the last one's story is off the list")
            XCTAssertEqual(hellos(table), before, "their ChatGPT answers no call of that table")
            XCTAssertTrue(settles { lobby.heard.contains { $0.hasPrefix("GET /stories") && $0.contains("Bearer ben") } })
        }
    }

    func testAnotherPlayerStaysAtATableOnAMac() throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let lobby = try FakeLobby(table: nil, next: .ben)
        defer {
            table.stop()
            lobby.stop()
        }
        let app = launch(
            "-uitest-signed-in", "-uitest-lobby", lobby.address, "-uitest-tokens", lobby.address + "/token", "-uitest-last",
            try table.start(relay: true))
        XCTAssertTrue(app.buttons["new.scan"].waitForExistence(timeout: patience))
        app.buttons["new.scan"].tap()
        XCTAssertTrue(app.buttons["link.last"].waitForExistence(timeout: patience))
        app.buttons["link.last"].tap()
        signedOutAtTheTable(app, table)
        let before = hellos(table)
        signIn(app).tap()
        XCTAssertTrue(settles { hellos(table) > before })
        XCTAssertTrue(app.buttons["table.leave"].exists)
    }

    /// Ann begins a story in the cloud, and her sign-in is refused there.
    private func atACloudTable(next: FakeLobby.Player, _ then: (XCUIApplication, FakeTable, FakeLobby) throws -> Void) throws {
        let table = try FakeTable(tape: "green", upTo: 6)
        let lobby = try FakeLobby(table: try table.start(relay: true), next: next)
        defer {
            table.stop()
            lobby.stop()
        }
        let app = launch("-uitest-signed-in", "-uitest-lobby", lobby.address, "-uitest-tokens", lobby.address + "/token")
        XCTAssertTrue(app.buttons["new.begin"].waitForExistence(timeout: patience))
        app.buttons["new.begin"].tap()
        signedOutAtTheTable(app, table)
        try then(app, table, lobby)
    }

    /// A model call comes, and the phone finds its sign-in refused.
    private func signedOutAtTheTable(_ app: XCUIApplication, _ table: FakeTable) {
        XCTAssertTrue(app.buttons["table.leave"].firstMatch.waitForExistence(timeout: patience))
        XCTAssertTrue(settles { hellos(table) > 0 && table.heard.contains { $0.contains(#""resume""#) } })
        table.calls()
        XCTAssertTrue(signIn(app).waitForExistence(timeout: patience))
    }

    /// The notice speaks the table's language, and this table's is Russian.
    private func signIn(_ app: XCUIApplication) -> XCUIElement { app.buttons["Войти через ChatGPT"] }

    private func hellos(_ table: FakeTable) -> Int { table.heard.count { $0.contains(#""type":"hello""#) } }
}
