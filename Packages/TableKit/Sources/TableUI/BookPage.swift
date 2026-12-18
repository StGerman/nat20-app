import Screen
import Seat
import SwiftUI

/// The arrivals book (page A, Stas 2026-12-18; CON-88): the book is the page. The form with what is
/// written in the ink hand, his "but"s in the margin, what the clerk says, and the answers in the
/// scene's dock with own words under them (Stas, 2026-12-18: the same component as a scene's). At the
/// reading each of his lines is a strike; signed, the book closes on the title page with the hero's
/// name. It draws a `BookScreen` and nothing else.
public struct BookPage: View {
    let book: BookScreen
    /// The table's view state: own words typed and not sent live in its draft, which a refused send
    /// (offline, under a notice) puts back.
    @Bindable var state: TableViewState
    let language: String
    let actions: TableActions
    @FocusState private var typing: Bool

    public init(book: BookScreen, state: TableViewState, language: String, actions: TableActions) {
        (self.book, self.state, self.language, self.actions) = (book, state, language, actions)
    }

    private var words: BookWords { BookWords(language) }

    public var body: some View {
        if book.closed {
            TitlePage(name: book.name ?? book.title, line: book.says.last ?? "") {
                VStack(spacing: 6) {
                    Button(action: actions.leave) {
                        Text(words.close).font(.body.weight(.semibold)).foregroundStyle(Theme.onAccent)
                            .frame(maxWidth: .infinity, minHeight: 56).background(Theme.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("book.close")
                    Text(words.kept).font(.subheadline).foregroundStyle(Theme.ink2).multilineTextAlignment(.center)
                        .frame(minHeight: 44)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }
        } else {
            page
        }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: 10) {
                    Text(book.title).font(Typeface.literata(22, relativeTo: .title2).weight(.semibold)).foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                    Rectangle().fill(Theme.rule).frame(height: 1.5).accessibilityHidden(true)
                }
                form
                if !book.description.isEmpty { margin(book.description.map { ($0, false, nil) }, ink: true) }
                if !book.observations.isEmpty { margin(book.observations.map { ($0.text, $0.struck, $0.strike) }, ink: false) }
                if !book.says.isEmpty { clerkSays }
                if book.open && !docked && !book.answers.isEmpty { answers }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.ground.ignoresSafeArea())
        .safeAreaBar(edge: .top, spacing: 0) { top }
        .safeAreaBar(edge: .bottom, spacing: 8) {
            if !book.open {
                writing
            } else if docked || book.ownWords != nil {
                dock
            }
        }
    }

    /// Leave the book, and Settings.
    private var top: some View {
        HStack {
            Button(action: actions.leave) {
                Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
            }
            .tableGlass(in: Circle())
            .accessibilityLabel(words.leave)
            .accessibilityIdentifier("book.leave")
            Spacer()
            Button(action: actions.settings) {
                Label(words.settings, systemImage: "gearshape").font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12).frame(height: 44)
            }
            .tableGlass(in: Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 12)
    }

    /// The seven ruled lines: the field's name, and what is written in the ink hand; a dot on the one he asks.
    private var form: some View {
        VStack(spacing: 0) {
            ForEach(book.rows, id: \.field) { row in
                HStack(alignment: .lastTextBaseline, spacing: 12) {
                    Text(words.field(row.field)).font(.caption.weight(.semibold))
                        .foregroundStyle(row.asked ? Theme.ink : Theme.ink2).frame(width: 92, alignment: .leading)
                    Text(row.written.map(firstLine) ?? "").font(Typeface.hand(23)).foregroundStyle(Theme.ink)
                        .lineLimit(1).truncationMode(.tail).frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 34, alignment: .bottom)
                .padding(.bottom, 3)
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.rule).frame(height: 1) }
                .overlay(alignment: .leading) {
                    if row.asked { Circle().fill(Theme.accent).frame(width: 6, height: 6).offset(x: -14) }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(row.asked ? .isSelected : [])
            }
        }
    }

    /// Lines in the hand: the description in ink, his "but"s in the second ink, struck ones crossed;
    /// at the reading each one still standing strikes when touched.
    private func margin(_ lines: [(text: String, struck: Bool, strike: Int?)], ink: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                let text = Text(line.text).font(Typeface.hand(20))
                    .strikethrough(line.struck, color: Theme.ink2)
                    .foregroundStyle(ink ? Theme.ink : Theme.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let number = line.strike, book.open {
                    Button {
                        actions.send(.option(.init(number: number)))
                    } label: {
                        HStack(spacing: 8) {
                            text
                            Text(words.strike).font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                        }
                        .frame(minHeight: 44)
                        .overlay(alignment: .bottom) { Rectangle().fill(Theme.rule).frame(height: 1) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(words.strike): \(line.text)")
                } else {
                    text.frame(minHeight: 26)
                }
            }
        }
    }

    /// What the clerk says now, under his pen.
    private var clerkSays: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(words.clerk, systemImage: "pencil.line").font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
            ForEach(Array(book.says.enumerated()), id: \.offset) { _, line in
                Text(line).font(Typeface.narration).lineSpacing(Typeface.narrationSpacing).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The table's answers as whole lines, at the foot of the page: a question may offer a dozen, so
    /// they scroll with it rather than stand in the bar.
    private var answers: some View {
        VStack(spacing: 6) {
            // By place: a row's number and an option's number may be the same.
            ForEach(Array(book.answers.enumerated()), id: \.offset) { _, answer in
                Button {
                    actions.send(answer.intent)
                } label: {
                    Text(answer.label).font(.body.weight(.medium)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).padding(.horizontal, 14)
                        .background(Theme.fill, in: RoundedRectangle(cornerRadius: 14))
                        .overlay { RoundedRectangle(cornerRadius: 14).stroke(Theme.rule) }
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityIdentifier("book.answers")
    }

    /// No question open: he is writing, so the page is not silent while the table thinks.
    private var writing: some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text(words.writing).font(.subheadline).foregroundStyle(Theme.ink2)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("book.writing")
    }

    /// A handful of answers stands in the dock, as a scene's moves do; a longer list (the book's own
    /// written answers, when the clerk's turn fell back) scrolls with the page.
    private var docked: Bool { !book.answers.isEmpty && book.answers.count <= Self.dockHolds }
    private static let dockHolds = 5

    /// The scene's dock (design §7.1, "Moves first"): the answers as whole lines, own words under them
    /// when the table offers them. While the player types, the lines fold away.
    private var dock: some View {
        VStack(alignment: .leading, spacing: 6) {
            if docked, !typing {
                ForEach(Array(book.answers.enumerated()), id: \.offset) { _, answer in
                    MoveLine(text: answer.label, style: answer.row || !asksRows ? .plain : .quiet) { actions.send(answer.intent) }
                }
            }
            if let ownWords = book.ownWords { field(ownWords) }
        }
        .padding(12)
        .tableGlass(in: RoundedRectangle(cornerRadius: 26))
        .padding(.horizontal, 12)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("book.dock")
    }

    /// The question's answers came as rows: what the table offers beside them is the quieter line.
    private var asksRows: Bool { book.answers.contains(where: \.row) }

    /// Own words: one field, a new line for the description's second line, and send.
    private func field(_ ownWords: BookScreen.Answer) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(prompt(ownWords.label), text: $state.typed, axis: .vertical)
                .lineLimit(1...4).focused($typing)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 22))
                .overlay { RoundedRectangle(cornerRadius: 22).stroke(Theme.rule) }
                .accessibilityIdentifier("book.ownWords")
            if !said.isEmpty {
                Button {
                    // As the dock does: the field empties, and a send the table can't take puts it back.
                    let text = said
                    state.typed = ""
                    typing = false
                    actions.send(.text(.init(text: text)))
                } label: {
                    Image(systemName: "arrow.up").font(.body.weight(.bold)).foregroundStyle(Theme.onAccent)
                        .frame(width: 44, height: 44).background(Theme.accent, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(words.send)
            }
        }
    }

    private var said: String { state.typed.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The offer's words as the field's prompt, without the full stop.
    private func prompt(_ label: String) -> String {
        label.hasSuffix(".") ? String(label.dropLast()) : label
    }

    private func firstLine(_ text: String) -> String {
        String(text.split(separator: "\n", omittingEmptySubsequences: false).first ?? "")
    }
}

/// The book's own frame words the table does not send (design §4.1), in the table's language. Each
/// goes to Vera before Stas.
struct BookWords {
    let leave: String
    let settings: String
    let send: String
    let clerk: String
    let strike: String
    let close: String
    let kept: String
    let writing: String
    private let fields: [String: String]

    init(_ language: String) {
        let ru = language == "ru"
        leave = ru ? "Выйти из книги" : "Leave the book"
        settings = ru ? "Настройки" : "Settings"
        send = ru ? "Отправить" : "Send"
        clerk = ru ? "Писарь" : "The clerk"
        strike = ru ? "Вычеркнуть" : "Strike"
        close = ru ? "Закрыть книгу" : "Close the book"
        kept = ru ? "Твой герой сохранён для следующих игр." : "Your hero is kept for the games to come."
        writing = ru ? "Писарь пишет…" : "The clerk is writing…"
        let ids = ["name", "pronoun", "species", "trade", "origin", "one_thing", "description"]
        let names =
            ru
            ? ["Имя", "Как говорить", "Кто", "Ремесло", "Прежде", "О себе", "Приметы"]
            : ["Name", "Spoken of as", "What you are", "Trade", "Before", "One thing", "Description"]
        fields = Dictionary(uniqueKeysWithValues: zip(ids, names))
    }

    /// A field's name; a field this build does not know shows its id.
    func field(_ id: String) -> String { fields[id] ?? id }
}
