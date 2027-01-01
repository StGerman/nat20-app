import XCTest

/// Where the app opens and how a player gets to a table (spec §5.1 to §5.3, §6): the entry states, the
/// scanner fed a table's code and another code, a deep link from outside, the camera refused.
@MainActor
final class EntryTests: AppTestCase {
    private let link = "fineprint://table?host=stas-air.local&port=4000&token=0123456789abcdef0123456789abcdef"

    func testSignedOutOpensOnSignInAndNeverOnTheLink() {
        let app = launch()
        XCTAssertTrue(app.buttons["signin.button"].waitForExistence(timeout: patience))
        XCTAssertFalse(app.buttons["link.scan"].exists)
    }

    func testSignedInOpensOnTheLinkWithLastTableOnlyWhenThereWasOne() {
        let app = launch("-uitest-signed-in")
        XCTAssertTrue(app.buttons["link.scan"].waitForExistence(timeout: patience))
        XCTAssertFalse(app.buttons["link.last"].exists)
        app.terminate()
        let again = launch("-uitest-signed-in", "-uitest-last", link)
        XCTAssertTrue(again.buttons["link.last"].waitForExistence(timeout: patience))
        XCTAssertEqual(again.buttons["link.last"].label, "Last table: stas-air")
    }

    func testAnotherCodeIsPassedOverAndATablesCodeSitsAtOnce() throws {
        let table = try FakeTable(tape: "green", upTo: 5)
        defer { table.stop() }
        let app = launch(
            "-uitest-signed-in", "-uitest-camera", "authorized", "-uitest-scan", "https://example.com/menu|\(try table.start())")
        app.buttons["link.scan"].tap()
        XCTAssertTrue(app.buttons["scanner.feed.0"].waitForExistence(timeout: patience))
        app.buttons["scanner.feed.0"].tap()
        XCTAssertTrue(app.buttons["scanner.cancel"].exists, "the camera stays open, without a word")
        app.buttons["scanner.feed.1"].tap()
        XCTAssertTrue(app.buttons["table.leave"].waitForExistence(timeout: patience))
        XCTAssertTrue(settles { felt(app).hasPrefix("code") }, "the table's code is felt, and the menu's is not: \(felt(app))")
        XCTAssertFalse(felt(app).hasPrefix("code code"))
    }

    func testTheCameraRefusedSaysWhyAndOffersToAllowIt() {
        let app = launch("-uitest-signed-in", "-uitest-camera", "denied")
        XCTAssertTrue(app.buttons["camera.allow"].waitForExistence(timeout: patience))
        XCTAssertEqual(app.staticTexts["link.line"].label, "Fine Print needs the camera to read the code on your Mac.")
    }

    func testALinkFromAnotherAppAsksFirst() {
        let app = launch("-uitest-signed-in")
        XCTAssertTrue(app.buttons["link.scan"].waitForExistence(timeout: patience))
        app.open(URL(string: link) ?? URL(fileURLWithPath: "/"))
        XCTAssertTrue(app.alerts["Sit at this table?"].waitForExistence(timeout: patience))
        app.alerts.buttons["Sit at the table"].tap()
        XCTAssertTrue(app.buttons["table.leave"].waitForExistence(timeout: patience))
    }

    func testALinkFromAnotherAppWaitsBehindTheSignIn() {
        let app = launch()
        XCTAssertTrue(app.buttons["signin.button"].waitForExistence(timeout: patience))
        app.open(URL(string: link) ?? URL(fileURLWithPath: "/"))
        XCTAssertFalse(app.alerts["Sit at this table?"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["signin.button"].exists)
    }
}

/// What the hand has been given since the launch, in order (`PlayedMark`).
@MainActor
func felt(_ app: XCUIApplication) -> String {
    let mark = app.descendants(matching: .any)["hand.played"]
    return mark.exists ? mark.label : "no mark"
}

/// What the things on the table have sounded with since the launch, in order (`PlayedMark`).
@MainActor
func heard(_ app: XCUIApplication) -> String {
    let mark = app.descendants(matching: .any)["sounds.played"]
    return mark.exists ? mark.label : "no mark"
}

/// Launches the app with every secret in memory, in English, the story written at `speed` words a minute:
/// with no limit but where a test says otherwise, and nil leaves it to Settings.
@MainActor
func launch(_ arguments: String..., more: [String] = [], speed: Int? = 0) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["-uitest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + arguments + more
    if let speed { app.launchArguments += ["-textSpeed", "<integer>\(speed)</integer>"] }
    app.launch()
    return app
}
