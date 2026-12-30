import ArtCache
import Screen
import Seat
import SwiftUI

/// The dock, "Moves first" (design §7.1, spec F4): with a question open on Story it is whole, the
/// table's moves leading and the player's own words under them; with none it shows who at the table is
/// thinking, and on Who's where, Map and People an open question is one line. While text the player has
/// not read waits under it, it is one line too (`DockFace`). Everything it offers comes from `Chrome`,
/// never from its own rules, and what of it stands is `DockParts`' to say.
struct DockView: View {
    let screen: Screen
    @Bindable var state: TableViewState
    let words: TableWords
    let art: ArtCache?
    let actions: TableActions
    /// "Turn the page" was tapped: the held place shows (decision 34).
    var turnPage: () -> Void = {}
    @FocusState private var typing: Bool
    @State private var health = HealthStand()
    /// The hero's health as it is shown: it changes after the last word of what was told (decision 56).
    @State private var shown = HealthShown()
    @State private var height: CGFloat = 0
    /// The bars stood in the open dock when the table's word on its suggestions came.
    @State private var barsStood = false
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.accessibilityReduceTransparency) private var solid

    private var dock: DockChrome { screen.chrome.dock }
    private var ended: Bool { dock.form == "ended" }

    var body: some View {
        let face = state.face(screen)
        let alone = fieldAlone(face)
        let shape = RoundedRectangle(cornerRadius: alone ? 24 : 30)
        panel(face)
            // The portrait beside the field leaves past this edge.
            .clipShape(shape)
            // The whole dock is measured behind the one line before it opens: it never covers unread text.
            .background(alignment: .bottom) {
                if let question = face.asked {
                    panel(.whole(question)).fixedSize(horizontal: false, vertical: true).hidden().disabled(true).accessibilityHidden(true)
                }
            }
            .tableGlass(in: shape)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: {
                height = $0
            }
            .overlay(alignment: .bottom) {
                if !solid {
                    Stage(
                        screen: screen, state: state, settle: actions.settle, dock: height,
                        page: state.dockBottom - state.topBarBottom)
                }
            }
            // The dock and the die's tile are one glass while they touch. The portrait's circle and the bar of
            // four stay out of it: at rest they would run together with the dock.
            .modifier(OneGlass())
            .modifier(HeroBeside(hero: alone ? hero : nil, gone: parts.side == .send, glass: true))
            .onGeometryChange(for: CGFloat.self) {
                $0.frame(in: .global).maxY
            } action: {
                state.dockBottom = $0
            }
            .padding(.horizontal, 12)
            // Around the glass, so that the dock grows and closes from its foot and the field stands still.
            .animation(suggestMotion, value: screen.view.suggest)
            .onChange(of: HealthShown.Moment(screen, writes: writes(face)), initial: true) { see($1) }
            .onChange(of: HealthStand.Moment(screen, hero: me), initial: true) { health.see($1) }
            .onChange(of: barsStand(face), initial: true) { barsStood = $1 }
            .onChange(of: suggestedAt(face), initial: true) { if let question = $1 { state.draft.see(at: question) } }
            // Opened by itself, it stays open for its question, whatever is told meanwhile; a card already
            // answered gives way to what is.
            .onChange(of: face, initial: true) { _, face in
                if case .whole(let question) = face, dock.open { state.opened(for: question) }
                if face == .readOn, !dock.open { state.opened(for: nil) }
            }
    }

    /// The bar moves by the change, and the hand and the ear are told of it.
    private func see(_ moment: HealthShown.Moment) {
        let before = shown.changes
        let blow = shown.see(moment)
        if shown.changes != before { state.healthMoved(blow: blow) }
    }

    private var parts: DockParts {
        DockParts(screen, draft: state.draft, typing: typing, healthStands: health.stands(at: .init(screen, hero: me)))
    }

    /// Something told is not written out yet. Whoever opened the moves over it decides by the health as it is.
    private func writes(_ face: DockFace) -> Bool {
        if case .whole = face { false } else { state.writes(screen) }
    }

    /// Before anything is shown, the health is the table's.
    private var me: Chrome.Hero? { shown.hero ?? screen.chrome.me }

    /// Nothing is left in the dock but the field: the glass itself is the field then.
    private func fieldAlone(_ face: DockFace) -> Bool {
        if case .whole = face { parts.field?.alone == true } else { false }
    }

    /// The question whose suggested lines themselves stand in the open dock (docs/dock-field-state-design.md §6).
    private func suggestedAt(_ face: DockFace) -> String? {
        if case .whole = face, case .suggested(.some) = parts.lines { screen.view.ask?.id } else { nil }
    }

    private func barsStand(_ face: DockFace) -> Bool {
        if case .whole = face { parts.lines == .suggested(nil) } else { false }
    }

    /// The bars give way to the lines, or close when none come. They never slide in, and lines that are ready
    /// when the dock opens are simply there.
    private var suggestMotion: Animation? {
        guard !still, barsStood, let state = screen.view.suggest?.state, state != .waiting else { return nil }
        return .fieldSpring
    }

    private var hero: DockHero? {
        screen.chrome.me.map { me in
            DockHero(handle: screen.view.me, name: me.name, hint: words.opensSheet, art: art) { state.overlay = .hero }
        }
    }

    private func panel(_ face: DockFace) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if parts.health, let me {
                HealthLine(hero: me, shown: shown, hint: words.opensSheet, open: { state.overlay = .hero }, drained: { shown.drained($0) })
            }
            line(face)
        }
        .padding(fieldAlone(face) ? 0 : 12)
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

    @ViewBuilder private func line(_ face: DockFace) -> some View {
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
            wayOut(words.leave, "dock.leave", actions.leave)
        case .newStory:
            wayOut(words.newStory, "dock.new", actions.newStory)
        case .whole:
            VStack(alignment: .leading, spacing: 8) {
                if parts.lines != .none {
                    DockLines(screen: screen, lines: parts.lines, state: state, words: words, art: art, actions: actions)
                }
                if let field = parts.field { wordsField(field) }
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
        .buttonStyle(PressStyle(in: Capsule(), on: .other))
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
        .buttonStyle(PressStyle(in: Capsule()))
    }

    /// The game is over or has stopped, and the story's last line says why: the way out (design §7.2, §11).
    private func wayOut(_ word: String, _ id: String, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            Text(word).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.fill2, in: Capsule())
        }
        .buttonStyle(PressStyle(in: Capsule(), on: .other))
        .accessibilityIdentifier(id)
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
        .buttonStyle(.pressRow)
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
        .buttonStyle(.pressRow)
        .disabled(!dock.open && !ended)
        .accessibilityIdentifier("dock.folded")
    }

    private var foldedLine: String {
        if case .ended(let text, _) = screen.view.dock { return text }
        return dock.placeholder
    }

    private func wordsField(_ field: DockParts.Field) -> some View {
        WordsField(
            draft: $state.draft, placeholder: placeholder(field), send: words.send, alone: field.alone, typing: $typing, id: "dock",
            submit: sendTyped
        )
        .onSubmit(sendTyped)
        .modifier(HeroBeside(hero: field.alone ? nil : hero, gone: parts.side == .send))
    }

    private func placeholder(_ field: DockParts.Field) -> String {
        if dock.form == "answer" { return dock.placeholder }
        return field.orOwn ? words.orWrite : words.typeHere
    }

    /// With no motion of its own: the field gives way to the waiting line at once, and an edge still on its
    /// way to the hero's place would carry the whole dock past the screen.
    private func sendTyped() {
        var still = Transaction()
        still.disablesAnimations = true
        if let intent = withTransaction(still, { state.draft.send() }) { actions.send(intent) }
    }
}
