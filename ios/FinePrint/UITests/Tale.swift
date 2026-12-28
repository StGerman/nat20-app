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
        (1...12).map(telling) + [health(13, 17), #"{"message":{"type":"unnarrated"}}"#, saying(14, "I knock.")]
    }

    /// The hero's Hit Points, of 20.
    static func health(_ number: Int, _ hp: Int) -> String {
        let me =
            #"{"conditions":[],"effects":[],"handle":"bren","hp":\#(hp),"hp_max":20,"life_state":"conscious","name":"Bren","temp_hp":0}"#
        let panel = #"{"creatures":[],"down":[],"mode":"explore","next":[],"me":\#(me)}"#
        return #"{"seq":\#(number),"event":{"kind":"situation","situation":\#(panel)}}"#
    }
}

/// Sits at a table that has told `Tale.told`.
@MainActor
func sit(at table: FakeTable) throws -> XCUIApplication {
    let app = launch("-uitest-signed-in", "-uitest-last", try table.start())
    app.buttons["link.last"].tap()
    XCTAssertTrue(app.staticTexts["I knock."].waitForExistence(timeout: patience))
    return app
}
