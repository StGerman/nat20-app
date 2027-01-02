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
            // The ask and what the table says after it (its suggestions) make the screen that waits.
            if let ask = view.ask { out[ask.id] = Screen(view) }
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
        #expect(book.answers.map(\.label) == ["Ann", "Tom", "Alex"])
        // The answers to his question are the ask's suggestions: a row is sent back as its words with
        // its number, and own words are the one option the table lists beside them.
        #expect(book.answers.map(\.number) == [1, 2, 3])
        #expect(book.answers.allSatisfy { $0.row })
        #expect(book.answers[0].intent == .text(.init(suggestion: .init(edited: false, n: 1), text: "Ann")))
        #expect(book.ownWords == .init(number: 1, label: "Say it in my own words."))
        #expect(book.rows.map(\.field) == ["name", "pronoun", "species", "trade", "origin", "one_thing", "description"])
        #expect(book.rows.allSatisfy { $0.written == nil })
        #expect(book.rows.filter(\.asked).map(\.field) == ["name"])
        #expect(book.says == ["\"I ask, you answer.\"", "\"We'll start with the name. It's what you'll be called.\""])
        #expect(screens["a1"]?.view.dock.form == "book")
    }

    @Test func aQuestionsAnswersAreRowsAndTheRestAreOptions() throws {
        // What the hero is: the answers are rows, and "Someone less common." is the table's option.
        let species = try book("a3")
        #expect(species.answers.filter(\.row).count == 5)
        #expect(species.answers.filter { !$0.row } == [.init(number: 1, label: "Someone less common.")])
        #expect(species.ownWords == nil)
        // After "Someone less common." the rows are the book's whole list, and that option has left
        // the screen: the page sent again ended it.
        let whole = try book("a5")
        #expect(whole.answers.count == 13)
        #expect(whole.answers.allSatisfy { $0.row })
        // The trade: four rows, and "None of these." opens the other eight. What the table offered at the page
        // before (the answers to his "but") is gone.
        let trade = try #require(screens.values.compactMap(\.book).first { $0.rows.contains { $0.asked && $0.field == "trade" } })
        #expect(trade.answers.filter(\.row).map(\.number) == [1, 2, 3, 4])
        #expect(trade.answers.filter { !$0.row } == [.init(number: 1, label: "None of these.")])
        #expect(trade.ownWords == nil)
    }

    /// Replies to his line are written while the question stands (nat20-table AGT-234): the page holds their
    /// places, and only until the table says what came.
    @Test func thePageHoldsThePlacesOfRowsStillBeingWritten() throws {
        func says(_ page: PageView, _ message: String) throws -> PageView {
            page.reduce(.message(try JSONDecoder().decode(Wire.HostMessage.self, from: Data(message.utf8))))
        }
        func book(_ page: PageView) throws -> BookScreen { try #require(page.bookScreen()) }
        let options = #"[{"number":1,"label":"My words.","act":{"kind":"own_words"}},{"number":2,"label":"Say nothing."}]"#
        var page = PageView()
        let hello = #"{"type":"hello","wire":1,"hash":"\#(Wire.hash)","run":"r","language":"en","handle":"hero","title":""}"#
        let blank = #"{"fields":[],"description":[],"observations":[],"closed":false}"#
        page = try says(page, hello)
        page = try says(page, #"{"type":"event","seq":1,"event":{"kind":"book","book":\#(blank)}}"#)
        page = try says(page, #"{"type":"event","seq":2,"event":{"kind":"options","lines":[],"choices":\#(options)}}"#)
        page = try says(page, #"{"type":"ask","id":"a1","prompt":{"kind":"book"}}"#)
        #expect(try !book(page).waiting)
        let written = try says(page, #"{"type":"suggest","state":"waiting"}"#)
        #expect(try book(written).waiting)
        #expect(try book(written).answers.map(\.label) == ["Say nothing."])
        let rows = try book(says(written, #"{"type":"suggest","state":"rows","rows":["Not me","Which buttons?"]}"#))
        #expect(!rows.waiting && rows.answers.map(\.label) == ["Not me", "Which buttons?", "Say nothing."])
        let none = try book(says(written, #"{"type":"suggest","state":"none"}"#))
        #expect(!none.waiting && none.answers.map(\.label) == ["Say nothing."])
        // Answered before they came: nothing waits on the page.
        #expect(try !book(written.reduce(.answered)).waiting)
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
        let reading = try book("a15")
        #expect(reading.observations.map(\.strike) == Array(1...reading.observations.count).map(Optional.init))
        #expect(reading.answers.count == 1)
        #expect(reading.ownWords == nil)
        let struck = try book("a16")
        #expect(struck.observations.map(\.struck) == [false, true, false, false, false])
        #expect(struck.observations.allSatisfy { $0.strike == nil })
        #expect(struck.answers.map(\.label) == ["Sign."])
        // What the margin shows is not said again under his pen: only his own words stay.
        #expect(struck.says.first == "\"Struck.\"")
        #expect(reading.says.allSatisfy { said in !reading.observations.contains { said.contains($0.text) } })
    }

    @Test func dictatedLinesAreTheDescription() throws {
        let book = try book("a14")
        // The last line is the book's own: what the hero carries (nat20-table CON-89).
        let lines = ["Halfling. Slight, dry.", "Ink on the fingers.", "Carries: quarterstaff."]
        #expect(book.description == lines)
        #expect(book.rows.first { $0.field == "description" }?.written == lines.joined(separator: "\n"))
    }

    @Test func theBarePageWritesWhatTheHeroSaidWhole() throws {
        // Nothing is written at the first question: the page holds no line of the hand.
        #expect(try book("a1").entries.isEmpty)
        // The name and how the hero is spoken of are one line.
        let named = try #require(try book("a2").entries.first)
        #expect(try book("a2").entries.count == 1)
        #expect(named.field == "name" && named.text == "Ann, she.")
        // The screen reader says both fields of the joined line, each under its own name.
        let fields = ["name": "Name", "pronoun": "Spoken of as", "trade": "Trade"]
        #expect(named.read { fields[$0] ?? $0 } == "Name: Ann. Spoken of as: She.")
        // Before his description the book's word for what the hero is stands as a line; once the
        // description opens with it, the word is said once, there.
        let trade = try #require(screens.values.compactMap(\.book).first { $0.rows.contains { $0.asked && $0.field == "trade" } })
        #expect(trade.entries.map(\.text) == ["Ann, she.", "Halfling"])
        #expect(trade.entries[1].read { $0 } == "species: Halfling")
        let described = try book("a14")
        #expect(described.entries.map(\.field) == ["name", "trade", "origin", "one_thing"])
        #expect(described.entries[1].text == "I know words that bend the world a little.")
        #expect(!described.entries.contains { $0.field == "description" })
    }

    @Test func theNameLineKeepsACapitalThatIsNoWordsStart() {
        #expect(BookScreen.spokenOf("Корней", "Он.") == "Корней, он.")
        #expect(BookScreen.spokenOf("Kit", "I go by they") == "Kit, I go by they.")
        #expect(BookScreen.spokenOf("Tom", "He, mostly!") == "Tom, he, mostly!")
    }

    @Test func signingClosesTheBookOnHisLastLine() throws {
        let book = try #require(screens["end"]?.book)
        #expect(book.closed)
        #expect(!book.open)
        #expect(book.answers.isEmpty)
        #expect(book.says.last == "\"Come back and tell me how it ends. I've left the column open.\"")
        #expect(screens["end"]?.view.dock.form == "ended")
    }

    @Test func theDoodleComesOnceTheTableNamesIt() throws {
        // No figure while the book does not yet hold what the hero is, the trade and "she".
        #expect(try book("a1").doodle == nil)
        #expect(try book("a2").doodle == nil)
        // From the trade's answer on the page names it, light and dark, and the signed book keeps it.
        let signed = try #require(screens["end"]?.book?.doodle)
        #expect(signed.path(dark: false) == "heroes/light/halfling-she-wizard.webp")
        #expect(signed.path(dark: true) == "heroes/dark/halfling-she-wizard.webp")
        #expect(try book("a14").doodle == signed)
    }

    @Test func aTableThatIsNoBookHasNoBookPage() {
        #expect(Screen(PageView()).book == nil)
    }
}
