import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The table's own visit to the arrivals book (`contract/seat/arrivals.jsonl`, pulled beside the
/// goldens by ci/pull-goldens.sh): what the table sent, replayed through the reducer, gives the book
/// page A draws (CON-88). Each answer the fixture's window sent is `answered`.
enum ArrivalsVisit {
    /// The screen after each ask of the first visit, by the ask's id.
    static func screens() throws -> [String: Screen] {
        let lines = try Goldens.lines("arrivals.jsonl")
        var view = PageView()
        var out: [String: Screen] = [:]
        var tables = 0
        for line in lines where !line.isEmpty {
            let step = try JSONValue(parsing: line)
            if step["admin"] != nil {
                tables += 1
                // The fixture's second table only opens and closes.
                if tables > 1 { break }
                continue
            }
            if step["page"] != nil {
                view = view.reduce(.answered)
                continue
            }
            guard let host = step["host"] else { continue }
            let text = String(bytes: try Tape.encoder.encode(host), encoding: .utf8) ?? ""
            let data = Data(text.replacingOccurrences(of: "$SEAT_HASH", with: Wire.hash).utf8)
            let message = try JSONDecoder().decode(Wire.HostMessage.self, from: data)
            view = view.reduce(.message(message))
            if case .ask(let ask) = message { out[ask.id] = Screen(view) }
        }
        out["end"] = Screen(view)
        return out
    }
}

@Suite struct BookTests {
    let screens: [String: Screen]

    init() throws {
        screens = try ArrivalsVisit.screens()
    }

    private func book(_ ask: String) throws -> BookScreen {
        try #require(screens[ask]?.book, "no book page at \(ask)")
    }

    @Test func theFirstQuestionOffersNamesAndOwnWords() throws {
        let book = try book("a1")
        #expect(book.title == "The arrivals book")
        #expect(book.open)
        #expect(book.answers.map(\.label) == ["Ann", "Tom", "Kit"])
        #expect(book.answers.map(\.number) == [1, 2, 3])
        #expect(book.ownWords == .init(number: 4, label: "Say it in my own words."))
        #expect(book.rows.map(\.field) == ["name", "pronoun", "species", "trade", "origin", "one_thing", "description"])
        #expect(book.rows.allSatisfy { $0.written == nil })
        #expect(book.rows.filter(\.asked).map(\.field) == ["name"])
        #expect(book.says == ["\"I ask, you answer.\"", "\"We'll start with the name. It's what you'll be called.\""])
        #expect(screens["a1"]?.view.dock.form == "book")
    }

    @Test func hisButMarksNoFieldAndHisLinesStartAfresh() throws {
        let book = try book("a2")
        #expect(book.name == "Ann")
        #expect(book.rows.first { $0.field == "pronoun" }?.written == "She.")
        #expect(book.rows.allSatisfy { !$0.asked })
        #expect(!book.says.contains("\"I ask, you answer.\""))
        #expect(book.observations.count == 1)
        // His "but" stands in the margin, and only there.
        #expect(book.observations.first?.text.hasPrefix("\"Good name.") == true)
        #expect(!book.says.contains { $0 == book.observations.first?.text })
        #expect(book.observations.allSatisfy { !$0.struck && $0.strike == nil })
        #expect(book.answers.map(\.label).contains("Say nothing."))
    }

    @Test func aNumberOffTheListLeavesThePageAsItWas() throws {
        // a3 was answered with 99: the table asked again (a4) with the same list and lines.
        let asked = try book("a3")
        let again = try book("a4")
        #expect(asked.rows == again.rows)
        #expect(asked.says == again.says)
        #expect(asked.answers == again.answers)
    }

    @Test func theReadingStrikesByTheLineTouched() throws {
        let reading = try book("a14")
        #expect(reading.observations.map(\.strike) == Array(1...reading.observations.count).map(Optional.init))
        #expect(reading.answers.count == 1)
        #expect(reading.ownWords == nil)
        let struck = try book("a15")
        #expect(struck.observations.map(\.struck) == [false, true, false, false, false])
        #expect(struck.observations.allSatisfy { $0.strike == nil })
        #expect(struck.answers.map(\.label) == ["Sign."])
        // What the margin shows is not said again under his pen: only his own words stay.
        #expect(struck.says.first == "\"Struck.\"")
        #expect(reading.says.allSatisfy { said in !reading.observations.contains { said.contains($0.text) } })
    }

    @Test func dictatedLinesAreTheDescription() throws {
        let book = try book("a13")
        #expect(book.description == ["Halfling. Slight, dry.", "Ink on the fingers."])
        #expect(book.rows.first { $0.field == "description" }?.written == "Halfling. Slight, dry.\nInk on the fingers.")
    }

    @Test func signingClosesTheBookOnHisLastLine() throws {
        let book = try #require(screens["end"]?.book)
        #expect(book.closed)
        #expect(!book.open)
        #expect(book.answers.isEmpty)
        #expect(book.says.last == "\"Come back and tell me how it ends. I've left the column open.\"")
        #expect(screens["end"]?.view.dock.form == "ended")
    }

    @Test func aTableThatIsNoBookHasNoBookPage() {
        #expect(Screen(PageView()).book == nil)
    }
}
