import XCTest

/// The arrivals book's field is the dock's own (`WordsField`): the arrow inside it, many lines, and the
/// words back in it when the table refuses them.
@MainActor
final class BookFieldTests: AppTestCase {
    func testTheBooksFieldKeepsRefusedWords() throws {
        let page =
            #"{"asking":"name","closed":false,"description":[],"observations":[],"#
            + #""fields":[{"field":"name"},{"field":"pronoun"},{"field":"species"},{"field":"trade"}]}"#
        let own = #"{"act":{"kind":"own_words"},"label":"Say it in my own words.","number":1}"#
        let table = try FakeTable(
            party: ["hero": "Hero"],
            [
                #"{"seq":1,"event":{"kind":"narration","speaker":"clerk","text":"\"What will you be called?\""}}"#,
                #"{"seq":2,"event":{"kind":"book","book":\#(page)}}"#,
                #"{"seq":3,"event":{"kind":"options","choices":[\#(own)],"lines":["1. Say it in my own words."]}}"#,
                #"{"message":{"type":"ask","id":"a1","prompt":{"kind":"book"}}}"#,
            ])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        app.buttons["link.last"].tap()
        let field = app.descendants(matching: .any)["book.field"]
        XCTAssertTrue(field.waitForExistence(timeout: patience))
        let line = field.frame.height

        field.tap()
        field.typeText("Ann the Third")
        let send = app.buttons["book.send"]
        XCTAssertTrue(send.waitForExistence(timeout: patience))
        XCTAssertEqual(field.frame.height, line, accuracy: 1, "the arrow takes no line of its own")
        XCTAssertLessThanOrEqual(send.frame.maxX, app.frame.maxX)

        field.typeText(" of the house by the old mill.\nWrite that down.")
        XCTAssertTrue(settles { field.frame.height > line + 10 }, "Return makes a new line in the book")
        XCTAssertTrue(settles { abs(send.frame.maxY - field.frame.maxY) <= 14 }, "the arrow stands at the last line")

        send.tap()
        XCTAssertTrue(send.waitForNonExistence(timeout: patience))
        table.play([#"{"message":{"type":"refused","why":"Not now."}}"#])
        XCTAssertTrue(send.waitForExistence(timeout: patience), "the words are back")
    }

    /// The table closes the book: his name is signed at the page's foot before the title page.
    func testTheClosedBookIsSignedFirst() throws {
        let table = try FakeTable(party: ["hero": "Ann"], [closing(false, 1)])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), "-uitest-hold")
        opensTheBook(app)
        table.play([closing(true, 2)])
        let signature = app.descendants(matching: .any)["book.signature"]
        XCTAssertTrue(signature.waitForExistence(timeout: patience))
        XCTAssertEqual(signature.label, "Ann")
        XCTAssertFalse(app.buttons["book.close"].exists, "the title page waits for the signature")
        XCTAssertTrue(settles { felt(app) == "signed" }, felt(app))
        XCTAssertTrue(heard(app).hasSuffix("sign theme-end"), heard(app))
        keep(app, "the book is signed")
    }

    /// The signature gives way to the title page by itself.
    func testTheSignedBookGivesWayToItsTitlePage() throws {
        let table = try FakeTable(party: ["hero": "Ann"], [closing(false, 1)])
        defer { table.stop() }
        let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
        opensTheBook(app)
        table.play([closing(true, 2)])
        XCTAssertTrue(app.buttons["book.close"].waitForExistence(timeout: patience))
        XCTAssertTrue(app.staticTexts["Ann"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["book.signature"].exists)
    }

    /// The table returns a line on the page as struck, and the pen crosses it, drawn or at once.
    func testALineOnThePageIsCrossedWhenTheTableStrikesIt() throws {
        func page(struck: Bool, _ seq: Int) -> String {
            #"{"event":{"kind":"book","book":{"closed":false,"description":[],"fields":[{"field":"name","written":"Ann"}],"#
                + #""observations":[{"struck":\#(struck),"text":"Owes money in three taverns."}]}},"seq":\#(seq)}"#
        }
        for speed in ["fast", "atOnce"] {
            let table = try FakeTable(party: ["hero": "Ann"], [page(struck: false, 1)])
            defer { table.stop() }
            let app = launch("-uitest-signed-in", "-uitest-last", try table.start(), "-animationSpeed", speed)
            opensTheBook(app)
            let line = app.staticTexts["Owes money in three taverns."]
            XCTAssertTrue(line.waitForExistence(timeout: patience))
            XCTAssertNotEqual(line.value as? String, "Struck out")
            table.play([page(struck: true, 2)])
            XCTAssertTrue(settles { line.value as? String == "Struck out" }, "\(speed): \(line.value ?? "nothing")")
            keep(app, "a struck line, \(speed)")
        }
    }

    /// The book with nothing but the name in it, still open or closed.
    private func closing(_ closed: Bool, _ seq: Int) -> String {
        #"{"event":{"kind":"book","book":{"closed":\#(closed),"description":[],"observations":[],"#
            + #""fields":[{"field":"name","written":"Ann"}]}},"seq":\#(seq)}"#
    }

    private func opensTheBook(_ app: XCUIApplication) {
        app.buttons["link.last"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["book.writing"].waitForExistence(timeout: patience))
    }
}
