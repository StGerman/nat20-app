import ArtCache
import Screen
import Seat
import SwiftUI

/// The dock, "Moves first" (design §7.1, spec F4): with a question open on Story it is whole, the
/// table's moves leading and the player's own words under them; with none it shows who at the table is
/// thinking, and on Who's where, Map and People an open question is one line. Everything it offers comes
/// from `Chrome`, never from its own rules.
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
    /// A card stays whole after the vote too, read-only, so the others' votes and the decision show.
    private var whole: Bool { (dock.open || dock.card != nil) && state.page == .story }
    private var ended: Bool { dock.form == "ended" }

    /// While the player types, the health line and the table's moves fold away; a card or a reaction
    /// stays, and the line with it (design §7.1).
    private var typingFolds: Bool { whole && typing && foldsWhileTyping(dock) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !typingFolds, let hero = screen.chrome.me {
                HealthLine(hero: hero, hint: words.opensSheet) { state.overlay = .hero }
            }
            if state.heldFrom != nil {
                oneWay(.bookOpen, words.turnPage, turnPage).accessibilityIdentifier("dock.turnPage")
            } else if screen.fightWaits {
                oneWay(.swords, FightWords(screen.chrome.language).enter) {
                    state.toFoot()
                    actions.enterFight()
                }
                .accessibilityIdentifier("dock.enterFight")
            } else if ended, state.page == .story {
                leaveLine
            } else if whole {
                VStack(alignment: .leading, spacing: 8) {
                    if hasLines(screen), !typingFolds {
                        DockLines(screen: screen, state: state, words: words, art: art, actions: actions)
                    }
                    if dock.open, fieldOpen { fieldRow }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("dock.whole")
            } else if let waiting = screen.waiting {
                waitingLine(waiting)
            } else {
                folded
            }
        }
        .padding(12)
        .tableGlass(in: RoundedRectangle(cornerRadius: 30))
        .padding(.horizontal, 12)
    }

    /// One line under the health while a new place or a fight waits for the reader, on every page
    /// (decisions 34 and 42).
    private func oneWay(_ mark: Mark, _ word: String, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            HStack(spacing: 8) {
                mark.image.resizable().frame(width: 20, height: 20)
                Text(word).font(.body.weight(.semibold))
            }
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.accent, in: Capsule())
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
        let inSight = state.page == .story && state.atFoot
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
