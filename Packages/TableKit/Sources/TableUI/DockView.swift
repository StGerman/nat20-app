import ArtCache
import Screen
import Seat
import SwiftUI

/// The dock, "Moves first" (design §7.1, spec F4): with a question open on Story it is whole, the
/// table's moves leading and the player's own words under them; with none it shows who at the table is
/// thinking, and on Who's where, Map and People an open question is one line. While text the player has
/// not read waits under it, it is one line too (`DockFace`). Everything it offers comes from `Chrome`,
/// never from its own rules.
struct DockView: View {
    let screen: Screen
    @Bindable var state: TableViewState
    let words: TableWords
    let art: ArtCache?
    let actions: TableActions
    /// "Turn the page" was tapped: the held place shows (decision 34).
    var turnPage: () -> Void = {}
    @FocusState private var typing: Bool

    private var dock: DockChrome { screen.chrome.dock }
    private var ended: Bool { dock.form == "ended" }

    var body: some View {
        let face = state.face(screen)
        panel(face)
            // The whole dock is measured behind the one line before it opens: it never covers unread text.
            .background(alignment: .bottom) {
                if let question = face.asked {
                    panel(.whole(question)).fixedSize(horizontal: false, vertical: true).hidden().disabled(true).accessibilityHidden(true)
                }
            }
            .tableGlass(in: RoundedRectangle(cornerRadius: 30))
            .onGeometryChange(for: CGFloat.self) {
                $0.frame(in: .global).maxY
            } action: {
                state.dockBottom = $0
            }
            .padding(.horizontal, 12)
            // Opened by itself, it stays open for its question, whatever is told meanwhile; a card already
            // answered gives way to what is.
            .onChange(of: face, initial: true) { _, face in
                if case .whole(let question) = face, dock.open { state.opened(for: question) }
                if face == .readOn, !dock.open { state.opened(for: nil) }
            }
    }

    private func panel(_ face: DockFace) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // While the player types, the health line and the table's moves fold away; a card or a
            // reaction stays, and the line with it (design §7.1).
            let folds = typing && foldsWhileTyping(dock)
            if !folds, let hero = screen.chrome.me {
                HealthLine(hero: hero, hint: words.opensSheet) { state.overlay = .hero }
            }
            line(face, folds: folds)
        }
        .padding(12)
        // Each question is measured anew, though it be as tall as the one before it.
        .background {
            if case .whole(let question) = face {
                Color.clear.onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    state.whole = (question, $0)
                }
                .id(question)
            }
        }
    }

    @ViewBuilder private func line(_ face: DockFace, folds: Bool) -> some View {
        switch face {
        case .readOn:
            quiet("chevron.down", words.readOn, Theme.ink, state.readOn).accessibilityIdentifier("dock.readOn")
        case .yourTurn(let question):
            quiet("chevron.up", words.yourTurn, Theme.accent) { state.open(for: question) }.accessibilityIdentifier("dock.yourTurn")
        case .card(let question):
            quiet("chevron.up", dock.card?.line ?? dock.placeholder, Theme.ink) { state.open(for: question) }
                .accessibilityIdentifier("dock.card")
        case .measuring:
            Color.clear.frame(height: Self.lineHeight)
        case .turnPage:
            oneWay(.bookOpen, words.turnPage, turnPage).accessibilityIdentifier("dock.turnPage")
        case .intoFight:
            oneWay(.swords, FightWords(screen.chrome.language).enter) {
                state.toFoot()
                actions.enterFight()
            }
            .accessibilityIdentifier("dock.enterFight")
        case .leave:
            leaveLine
        case .whole:
            VStack(alignment: .leading, spacing: 8) {
                if hasLines(screen), !folds {
                    DockLines(screen: screen, state: state, words: words, art: art, actions: actions)
                }
                if dock.open, fieldOpen { fieldRow }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("dock.whole")
        case .waiting(let waiting):
            waitingLine(waiting)
        case .folded:
            folded
        }
    }

    private static let lineHeight: CGFloat = 48

    /// One line under the health while a new place or a fight waits for the reader, on every page
    /// (decisions 34 and 42).
    private func oneWay(_ mark: Mark, _ word: String, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            HStack(spacing: 8) {
                mark.image.resizable().frame(width: 20, height: 20)
                Text(word).font(.body.weight(.semibold))
            }
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: Self.lineHeight)
            .background(Theme.accent, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    /// The same line where the reader only turns the page or opens the moves (decision 41): it decides
    /// nothing, so it is not filled with the accent.
    private func quiet(_ arrow: String, _ word: String, _ colour: Color, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            HStack(spacing: 8) {
                Image(systemName: arrow).font(.subheadline.weight(.semibold))
                Text(word).font(.body.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 14)
            .foregroundStyle(colour)
            .frame(maxWidth: .infinity, minHeight: Self.lineHeight)
            .background(Theme.fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    /// The game is over or has stopped, and the story's last line says why: the way out (design §7.2, §11).
    private var leaveLine: some View {
        Button(action: actions.leave) {
            Text(words.leave).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.fill2, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("dock.leave")
    }

    /// Who is thinking, and whose turn it is not (decision 38). With the story's foot out of sight the
    /// words name the wait instead, and a tap goes back to it.
    private func waitingLine(_ waiting: WaitingScreen) -> some View {
        let said = WaitingWords(screen.chrome.language)
        let inSight = state.page == .story && state.stand.atFoot
        return Button(action: state.toFoot) {
            PartyRow(waiting: waiting, line: said.line(waiting, on: screen.view.busy, footInSight: inSight), art: art)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!inSight)
        .accessibilityLabel(said.spoken(waiting))
        .accessibilityRemoveTraits(inSight ? .isButton : [])
        .accessibilityIdentifier("dock.waiting")
    }

    /// One line under the health: on another page the question waiting on Story, or why the game has
    /// ended, and a tap goes there; else the table's own words for its wait.
    private var folded: some View {
        Button {
            state.page = .story
        } label: {
            Text(foldedLine).font(.subheadline).foregroundStyle(dock.open ? Theme.accent : Theme.ink2)
                .multilineTextAlignment(.leading)
                // Why a game stopped runs longer than a line, and the row holds two.
                .lineLimit(ended ? 2 : 1).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!dock.open && !ended)
        .accessibilityIdentifier("dock.folded")
    }

    private var foldedLine: String {
        if case .ended(let text) = screen.view.dock { return text }
        return dock.placeholder
    }

    /// The player's own words, the full width of the dock: "What do you do? Type it here", or "Or write
    /// your own" under the table's moves, and Send once it holds words.
    private var fieldRow: some View {
        HStack(spacing: 10) {
            TextField(placeholder, text: $state.typed, axis: .vertical)
                .lineLimit(1...4)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .frame(minHeight: 44)
                .background(Theme.fill, in: Capsule())
                .focused($typing)
                .accessibilityIdentifier("dock.field")
                .onSubmit(sendTyped)
            if !state.typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button(words.send, action: sendTyped)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            }
        }
    }

    /// A pick, a level-up and the road are chosen from the list only (design §7.1).
    private var fieldOpen: Bool {
        let prompt = screen.view.ask?.prompt
        return prompt != .pick && prompt != .levelUp && prompt != .road
    }

    private var placeholder: String {
        if dock.form == "answer" { return dock.placeholder }
        return dock.chips.isEmpty && dock.card == nil ? words.typeHere : words.orWrite
    }

    private func sendTyped() {
        let text = state.typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        state.typed = ""
        actions.send(.text(.init(text: text)))
    }
}

/// The moves fold away while the player types, for every question with moves; a card's choices and a
/// reaction's answers stay, since they are the question being answered (design §7.1, Stas 2026-12-05).
func foldsWhileTyping(_ dock: DockChrome) -> Bool {
    dock.card == nil && dock.sheet?.reaction == nil
}

/// Whether `DockLines` has anything to draw. With nothing, the dock is the field alone: an empty stack
/// would still take the gap above the field and push it off the glass's middle.
func hasLines(_ screen: Screen) -> Bool {
    let dock = screen.chrome.dock
    return dock.refusal != nil || dock.budget != nil || !dock.spent.isEmpty || dock.card != nil
        || screen.view.card?.card["text"]?.string != nil
        || (dock.sheet?.lead ?? dock.sheet?.question) != nil
        || dock.sheet?.reaction != nil || dock.sheet?.forced == true
        || !dock.chips.isEmpty || dock.more != nil || dock.search != nil
}
