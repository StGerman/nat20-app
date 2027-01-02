import Seat

/// The clerk's speaker id: his lines come as `narration` from him (nat20-table protocol §10).
let clerk = "clerk"

/// Swift's own (CON-88, own-hero design §4.1 to §4.6): the arrivals book as the visit stands.
public struct BookState: Equatable, Sendable, Encodable {
    /// The page as the table last sent it (`book`): the fields, the description, his observations.
    public var page: JSONValue = .null
    /// The clerk's lines since his last question was asked, which stand under the form.
    public var says: [String] = []
    /// A question was asked since his last line: his next line starts the lines afresh.
    var askedSince = false
}

extension PageView {
    /// The table's page of the book: kept whole, as it says the page stands now.
    func booked(_ event: TableEvent) -> PageView {
        var page = self
        var book = page.book ?? BookState()
        book.page = event.body["book"] ?? .null
        page.book = book
        // The page moved on: what the table offered at the page before is gone, and a question whose
        // answers all come as suggestions sends no list of its own (nat20-table decision 0147).
        page.options = nil
        return page
    }

    /// One line of the clerk's: after a question was asked, it starts his lines afresh.
    func clerkSaid(_ text: String) -> PageView {
        var page = self
        var book = page.book ?? BookState()
        if book.askedSince {
            book.says = []
            book.askedSince = false
        }
        if !text.isEmpty { book.says.append(text) }
        page.book = book
        return page
    }

    /// His line without the observations the margin already shows: his "but" is not said a second
    /// time under his pen, and at the reading and after a strike only his own words stay ("Struck.").
    /// Nil when nothing is left.
    private static func unrepeated(_ said: String, _ observations: [BookScreen.Line]) -> String? {
        var left = said
        for line in observations where !line.text.isEmpty { left = left.replacingOccurrences(of: line.text, with: "") }
        left = left.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        return left.isEmpty ? nil : left
    }

    /// The book's page as the screen draws it, while a visit is open; nil at any other table.
    public func bookScreen() -> BookScreen? {
        guard let book else { return nil }
        let page = book.page
        let choices = (dock.options?.body["choices"]?.array ?? []).map(Choice.init)
        let offered = ask?.prompt == .book ? choices : []
        let pairs = offered.compactMap { choice in choice.act?["observation"]?.int.map { ($0, choice.number) } }
        let strikes = Dictionary(pairs, uniquingKeysWith: { first, _ in first })
        let observations = (page["observations"]?.array ?? []).enumerated().map { index, line in
            BookScreen.Line(text: line["text"]?.string ?? "", struck: line["struck"]?.truthy ?? false, strike: strikes[index])
        }
        let own = offered.first { $0.act?["kind"]?.string == "own_words" }
        let asking = spoken(page["asking"]?.string)
        let rows = (page["fields"]?.array ?? []).map { field in
            let id = field["field"]?.string ?? ""
            return BookScreen.Row(field: id, written: spoken(field["written"]?.string), asked: id == asking)
        }
        var out = BookScreen(
            title: hello?.hello.title ?? "", rows: rows, description: (page["description"]?.array ?? []).compactMap(\.string),
            observations: observations, says: book.says.compactMap { Self.unrepeated($0, observations) },
            closed: page["closed"]?.truthy ?? false)
        // The answers to his question come as the ask's suggestions (decision 0147); what the table
        // offers besides ("Someone less common.", the answers to a "but", "Sign.") as options.
        let suggested = ask?.prompt == .book && suggest?.state == .rows ? suggest?.rows ?? [] : []
        out.answers =
            suggested.enumerated().map { BookScreen.Answer(number: $0.offset + 1, label: $0.element, row: true) }
            + offered.filter { $0.act == nil }.map { BookScreen.Answer(number: $0.number, label: $0.label) }
        out.ownWords = own.map { BookScreen.Answer(number: $0.number, label: $0.label) }
        out.open = ask?.prompt == .book
        out.waiting = out.open && suggest?.state == .waiting
        out.doodle = PlaceDrawing(page["doodle"])
        return out
    }
}

/// The arrivals book as the screen draws it (the bare page, Stas 2026-12-19): what the hero said, the
/// clerk's own lines, what he says now, and the answers the table offers. Every word on it is the table's.
public struct BookScreen: Equatable, Sendable, Encodable {
    /// One field of the form: its id (the app names it), what is written, and whether he asks it now
    /// (the table's `asking`).
    public struct Row: Equatable, Sendable, Encodable {
        public var field: String
        public var written: String?
        public var asked: Bool
    }

    /// One of his observations: struck or not, and the number that strikes it while the reading offers it.
    public struct Line: Equatable, Sendable, Encodable {
        public var text: String
        public var struck: Bool
        public var strike: Int?
    }

    /// An answer the table offers, by its number: an option's, or a suggestion row's place from 1.
    public struct Answer: Equatable, Sendable, Encodable {
        public var number: Int
        public var label: String
        /// One of the ask's suggestions: sent back as its words with the row's number.
        public var row = false

        /// What pressing it sends.
        public var intent: Wire.PlayerIntent {
            row ? .text(.init(suggestion: .init(edited: false, n: number), text: label)) : .option(.init(number: number))
        }
    }

    /// The book's name, as the table titles it.
    public var title: String
    public var rows: [Row]
    /// The description's lines as he wrote them.
    public var description: [String]
    public var observations: [Line]
    /// His lines since his last question was asked.
    public var says: [String]
    /// The book is signed and closed.
    public var closed: Bool
    /// The answers to press: the suggestions' rows first, then the table's options in its order, own
    /// words and strikes apart.
    public var answers: [Answer] = []
    /// Own words, when offered: the field's prompt is its label.
    public var ownWords: Answer?
    /// The book waits on the hero.
    public var open = false
    /// The table is still writing the rows of `answers`: bars hold their places until they come, or none do
    /// (nat20-table CON-174).
    public var waiting = false
    /// The hero's doodle (nat20-table CON-110, own-hero design §4.6): the pencil figure the table names
    /// once what the hero is, the trade and how the hero is spoken of are written; light and dark.
    public var doodle: PlaceDrawing?

    /// The name written in the book.
    public var name: String? { rows.first { $0.field == "name" }?.written }

    /// One line of the ink hand on the bare page: the field it answers (the screen reader's word for
    /// it) and the words, whole.
    public struct Entry: Equatable, Sendable, Encodable {
        public var field: String
        public var text: String
        /// The fields a joined line answers, each with its own words: the name's line is the name and
        /// how the hero is spoken of.
        public var parts: [Entry] = []

        /// The line as the screen reader says it, every field under its name ("Name: Ann. Spoken of
        /// as: She."): the page prints no field names, so a joined line must not lose the second one.
        public func read(_ name: (String) -> String) -> String {
            guard !parts.isEmpty else { return "\(name(field)): \(text)" }
            return parts.map { part in
                let said = "\(name(part.field)): \(part.text)"
                return said.last.map { ".!?…".contains($0) } == true ? said : said + "."
            }
            .joined(separator: " ")
        }
    }

    /// What the hero said, as the bare page writes it (Stas, 2026-12-19): the name with how the hero is
    /// spoken of on one line ("Ann, she."), then every other answer whole, in the book's order. A line
    /// is there once it is written. The description is the clerk's, so it is not among them, and the
    /// book's own word for what the hero is steps aside once his description opens with it.
    public var entries: [Entry] {
        func written(_ id: String) -> String? { rows.first { $0.field == id }?.written }
        var out: [Entry] = []
        switch (written("name"), written("pronoun")) {
        case (let name?, let pronoun?):
            let parts = [Entry(field: "name", text: name), Entry(field: "pronoun", text: pronoun)]
            out.append(Entry(field: "name", text: Self.spokenOf(name, pronoun), parts: parts))
        case (let name?, nil): out.append(Entry(field: "name", text: name))
        case (nil, let pronoun?): out.append(Entry(field: "pronoun", text: pronoun))
        case (nil, nil): break
        }
        for row in rows where !["name", "pronoun", "description"].contains(row.field) {
            guard let text = row.written else { continue }
            if row.field == "species", let opens = description.first, opens.hasPrefix(text) { continue }
            out.append(Entry(field: row.field, text: text))
        }
        return out
    }

    /// "Ann" and "She." as one line, "Ann, she.": the pronoun's capital goes when a word starts it.
    static func spokenOf(_ name: String, _ pronoun: String) -> String {
        var said = pronoun
        if let first = said.first, first.isUppercase, said.dropFirst().first?.isLowercase == true {
            said = first.lowercased() + said.dropFirst()
        }
        let line = "\(name), \(said)"
        return line.last.map { ".!?…".contains($0) } == true ? line : line + "."
    }
}
