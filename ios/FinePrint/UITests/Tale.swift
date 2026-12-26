import XCTest

/// A made-up evening, for the tests that need a story of a known length.
enum Tale {
    static let party = ["bren": "Bren", "ilsa": "Ilsa", "kit": "Kit", "torva": "Torva"]

    static func line(_ number: Int) -> String {
        "\(number). The mill stands still over the black water, and nobody at the door says a word about the light in the loft."
    }

    static func telling(_ number: Int) -> String {
        #"{"seq":\#(number),"event":{"kind":"narration","speaker":"dm","text":"\#(line(number))"}}"#
    }

    /// The line over and over, in one paragraph.
    static func paragraph(_ number: Int, times: Int) -> String {
        let text = Array(repeating: line(number), count: times).joined(separator: " ")
        return #"{"seq":\#(number),"event":{"kind":"narration","speaker":"dm","text":"\#(text)"}}"#
    }

    static func saying(_ number: Int, _ words: String) -> String {
        #"{"seq":\#(number),"event":{"kind":"said","intent":{"kind":"text","text":"\#(words)"},"text":"\#(words)"}}"#
    }

    static func speech(_ number: Int, _ who: String, _ words: String) -> String {
        #"{"seq":\#(number),"event":{"kind":"speech","speaker":"\#(who)","text":"\#(words)"}}"#
    }

    static let ask = #"{"message":{"id":"a1","prompt":{"kind":"explore"},"type":"ask"}}"#

    /// Enough of a story to scroll back in, the hero's health, and his own words last: all of it is read.
    static var told: [String] {
        let me =
            #"{"conditions":[],"effects":[],"handle":"bren","hp":17,"hp_max":20,"life_state":"conscious","name":"Bren","temp_hp":0}"#
        let panel = #"{"creatures":[],"down":[],"mode":"explore","next":[],"me":\#(me)}"#
        return (1...12).map(telling) + [
            #"{"seq":13,"event":{"kind":"situation","situation":\#(panel)}}"#, #"{"message":{"type":"unnarrated"}}"#,
            saying(14, "I knock."),
        ]
    }
}

/// Sits at a table that has told `Tale.told`.
@MainActor
func sit(at table: FakeTable) throws -> XCUIApplication {
    let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
    app.buttons["link.last"].tap()
    XCTAssertTrue(app.staticTexts["I knock."].waitForExistence(timeout: 10))
    return app
}

/// Reads to the story's end and opens the moves, in as many taps as this phone's page needs.
@MainActor
func readToTheMoves(_ app: XCUIApplication) -> Bool {
    let whole = app.otherElements["dock.whole"]
    for _ in 0..<12 where !whole.waitForExistence(timeout: 1) {
        for tap in ["dock.readOn", "dock.yourTurn"] where app.buttons[tap].exists { app.buttons[tap].tap() }
    }
    return whole.exists
}

/// On a machine that stands still one look can outlast the whole wait, and its answer comes too late to count:
/// the last look is the one that tells, as in `waitForExistence`.
@MainActor
func hittable(_ element: XCUIElement) -> Bool {
    let shown = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND hittable == true"), object: element)
    return XCTWaiter().wait(for: [shown], timeout: 5) == .completed || (element.exists && element.isHittable)
}
