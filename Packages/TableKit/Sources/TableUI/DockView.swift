import ArtCache
import Screen
import Seat
import SwiftUI

/// The dock, "Moves first" (design §7.1, spec F4): with a question open on Story or Who's where it is
/// whole, the table's moves leading and the player's own words under them; with none, or on Map and
/// People, it folds to one line. Everything it offers comes from `Chrome`, never from its own rules.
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
    private var whole: Bool { (dock.open || dock.card != nil) && (state.page == .story || state.page == .place) }

    var body: some View {
        Group {
            if state.heldFrom != nil {
                turnLine
            } else if whole {
                VStack(alignment: .leading, spacing: 8) {
                    // While the player types, the table's moves fold away; a card or a reaction stays (design §7.1).
                    if hasLines(screen), !(typing && foldsWhileTyping(dock)) {
                        DockLines(screen: screen, state: state, words: words, art: art, actions: actions)
                    }
                    if dock.open { fieldRow }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("dock.whole")
            } else {
                folded
            }
        }
        .padding(12)
        .tableGlass(in: RoundedRectangle(cornerRadius: 30))
        .padding(.horizontal, 12)
    }

    /// The dock is one line while a new place waits for the reader, on every page (decision 34).
    private var turnLine: some View {
        HStack(spacing: 12) {
            HeroPortrait(hero: screen.chrome.me, handle: heroHandle(screen), art: art) { state.overlay = .hero }
            Button(action: turnPage) {
                HStack(spacing: 8) {
                    Mark.bookOpen.image.resizable().frame(width: 20, height: 20)
                    Text(words.turnPage).font(.body.weight(.semibold))
                }
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Theme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("dock.turnPage")
        }
    }

    /// One line: the portrait with its health, and who the table waits on or the question waiting on Story.
    private var folded: some View {
        HStack(spacing: 12) {
            HeroPortrait(hero: screen.chrome.me, handle: heroHandle(screen), art: art) { state.overlay = .hero }
            Button {
                if dock.open { state.page = .story }
            } label: {
                Text(foldedLine).font(.subheadline).foregroundStyle(dock.open ? Theme.accent : Theme.ink2)
                    .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(!dock.open)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dock.folded")
    }

    private var foldedLine: String {
        if case .ended(let text) = screen.view.dock { return text }
        return dock.placeholder
    }

    /// The portrait and the player's own words: "What do you do? Type it here", or "Or write your own"
    /// under the table's moves, and Send once it holds words.
    private var fieldRow: some View {
        HStack(spacing: 10) {
            HeroPortrait(hero: screen.chrome.me, handle: heroHandle(screen), art: art) { state.overlay = .hero }
            if fieldOpen {
                TextField(placeholder, text: $state.typed, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.horizontal, 14).padding(.vertical, 10)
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
            } else {
                Spacer()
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

/// The hero's face from the table's art, its initial until it comes, with a health bar under it; a tap opens «Лист».
struct HeroPortrait: View {
    let hero: Chrome.Hero?
    let handle: String?
    let art: ArtCache?
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(spacing: 3) {
                Portrait(handle: handle, name: hero?.name ?? "", size: 40, art: art)
                Capsule().fill(Theme.fill2).frame(width: 36, height: 4)
                    .overlay(alignment: .leading) {
                        Capsule().fill(hero?.low == true ? Theme.harm : Theme.heal).frame(width: 36 * health, height: 4)
                    }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(hero.map { "\($0.name), \($0.health) \($0.hpText)" } ?? "")
        .accessibilityIdentifier("dock.hero")
    }

    private var health: CGFloat {
        guard let hero, hero.hpMax > 0 else { return 0 }
        return CGFloat(max(0, min(1, hero.hp / hero.hpMax)))
    }
}

/// The hero's handle once the table has shown the seat its first situation, and nil before: the table
/// serves a face only once its data has named it (`ArtGate`), so asking at `hello` gets a 404.
func heroHandle(_ screen: Screen) -> String? {
    screen.chrome.me == nil ? nil : screen.view.hello?.hello.handle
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
        || !dock.chips.isEmpty || dock.more != nil
}
