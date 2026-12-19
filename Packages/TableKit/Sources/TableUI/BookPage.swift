import ArtCache
import Screen
import Seat
import SwiftUI

/// The arrivals book (CON-88): the book is the page, and the page is bare (Stas, 2026-12-19: no printed
/// words). What the hero said stands whole in the ink hand, the clerk's own lines under a short rule in
/// the second ink, then what he says, and the answers in the scene's dock with own words under them
/// (Stas, 2026-12-18: the same component as a scene's). At the reading each of his "but"s is a strike;
/// signed, the book closes on the title page with the hero's name. It draws a `BookScreen` and nothing else.
public struct BookPage: View {
    let book: BookScreen
    /// The table's view state: own words typed and not sent live in its draft, which a refused send
    /// (offline, under a notice) puts back.
    @Bindable var state: TableViewState
    let language: String
    /// Where the hero's doodle comes from; none in a preview.
    let art: ArtCache?
    let actions: TableActions
    @FocusState private var typing: Bool
    @Environment(\.colorScheme) private var scheme

    public init(book: BookScreen, state: TableViewState, language: String, art: ArtCache? = nil, actions: TableActions) {
        (self.book, self.state, self.language, self.art, self.actions) = (book, state, language, art, actions)
    }

    private var words: BookWords { BookWords(language) }

    public var body: some View {
        pages
            // The hero's doodle is asked for as soon as the page names it, both themes, so the signed
            // book opens on it at once.
            .task(id: book.doodle) {
                guard let art, let doodle = book.doodle else { return }
                for path in [doodle.light, doodle.dark] { _ = try? await art.image(path, pixels: ArtAhead.drawingPixels) }
            }
    }

    @ViewBuilder private var pages: some View {
        if book.closed {
            TitlePage(
                name: book.name ?? book.title, line: book.says.last ?? "", doodle: book.doodle?.path(dark: scheme == .dark), art: art
            ) {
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
            VStack(alignment: .leading, spacing: 18) {
                VStack(spacing: 10) {
                    Text(book.title).font(Typeface.literata(22, relativeTo: .title2).weight(.semibold)).foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                    Rectangle().fill(Theme.rule).frame(height: 1.5).accessibilityHidden(true)
                }
                if !book.entries.isEmpty || hisLines { written }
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

    /// The page's hand: what the hero said, each answer whole and the name line larger, then the clerk's
    /// own lines under a short rule. A line is there once it is written.
    private var written: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(book.entries.enumerated()), id: \.offset) { _, entry in
                let heads = entry.field == "name"
                Text(entry.text).font(Typeface.hand(heads ? 27 : 22).weight(heads ? .semibold : .medium))
                    .foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(entry.read(words.field))
            }
            if hisLines {
                Rectangle().fill(Theme.ink3).frame(width: 56, height: 1).padding(.top, 10).padding(.bottom, 6)
                    .accessibilityHidden(true)
                if !book.description.isEmpty {
                    // One thing to the screen reader, under the field's name the page no longer prints.
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(book.description.enumerated()), id: \.offset) { _, line in small(line, struck: false) }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(words.field("description")): \(book.description.joined(separator: " "))")
                }
                ForEach(Array(book.observations.enumerated()), id: \.offset) { _, line in observation(line) }
            }
        }
    }

    /// The clerk wrote something of his own: the description, or a "but".
    private var hisLines: Bool { !book.description.isEmpty || !book.observations.isEmpty }

    /// One of the clerk's lines: the small hand in the second ink, a struck one crossed.
    private func small(_ text: String, struck: Bool) -> some View {
        Text(text).font(Typeface.hand(19).weight(.medium)).strikethrough(struck, color: Theme.ink2)
            .foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One of his "but"s; at the reading each one still standing strikes when touched.
    @ViewBuilder
    private func observation(_ line: BookScreen.Line) -> some View {
        if let number = line.strike, book.open {
            Button {
                actions.send(.option(.init(number: number)))
            } label: {
                HStack(spacing: 8) {
                    small(line.text, struck: line.struck)
                    Text(words.strike).font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                }
                .frame(minHeight: 44)
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.rule).frame(height: 1) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(words.strike): \(line.text)")
        } else {
            small(line.text, struck: line.struck)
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

    /// A field's name, for the screen reader only (the bare page prints none); a field this build does
    /// not know gives its id.
    func field(_ id: String) -> String { fields[id] ?? id }
}
