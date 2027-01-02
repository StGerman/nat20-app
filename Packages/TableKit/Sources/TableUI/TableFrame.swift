import ArtCache
import Screen
import SwiftUI

/// The table (design §7.1, spec §5.6): the top with leave, the place and Settings; the pages, the
/// swipe running Story, Who's where and Map, People from the bar only; the dock above the bar of four.
/// It draws a `Screen` and nothing else: every rule was applied before it got here.
public struct TableFrame: View {
    let screen: Screen
    @Bindable var state: TableViewState
    let art: ArtCache?
    let actions: TableActions

    public init(screen: Screen, state: TableViewState, art: ArtCache?, actions: TableActions) {
        self.screen = screen
        self.state = state
        self.art = art
        self.actions = actions
    }

    private var words: TableWords { TableWords(screen.chrome.language) }
    /// The title of the adventure that follows, once the reader has turned the last page of this one.
    private var following: String? { state.turned ? screen.view.follows : nil }

    public var body: some View {
        pages
            .overlay {
                if let opening = state.opening { SceneOpeningPage(opening: opening, art: art).transition(.opacity) }
            }
            .background(Theme.ground.ignoresSafeArea())
            // Bars over the story, not beside it: the story scrolls under their glass, with the system's
            // soft edge under each, and the opener's picture runs up to the top edge.
            .safeAreaBar(edge: .top, spacing: 0) {
                TopBar(chrome: screen.chrome, words: words, actions: actions, overPlace: state.page == .place)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.frame(in: .global).maxY
                    } action: {
                        state.topBarBottom = $0
                    }
            }
            .safeAreaBar(edge: .bottom, spacing: 8) {
                VStack(spacing: 8) {
                    DockView(screen: screen, state: state, words: words, art: art, actions: actions, turnPage: pageTurned)
                    if !state.keyboardUp { BottomBar(chrome: screen.chrome, state: state, words: words) }
                }
                .onGeometryChange(for: CGFloat.self) {
                    $0.frame(in: .global).minY
                } action: {
                    state.dockTop = $0
                }
            }
            .overlay { SolidStage(screen: screen, state: state, settle: actions.settle) }
            .overlay { TileTouch(state: state) }
            // An open level-up choice is its own page over the table (CON-88), with the top bar on it, so
            // the player can still leave or open Settings.
            .overlay {
                if let levelUp = screen.levelUp {
                    LevelUpPage(page: levelUp, language: screen.chrome.language, send: actions.send)
                        .safeAreaBar(edge: .top, spacing: 0) { TopBar(chrome: screen.chrome, words: words, actions: actions) }
                        .transition(.opacity)
                }
            }
            // The last page is turned, and another adventure follows: its title page over everything (CON-156),
            // for VoiceOver too.
            .accessibilityHidden(following != nil)
            .overlay {
                if let following {
                    FollowingPage(title: following, state: state, words: words, actions: actions)
                }
            }
            // A bottom safe area far taller than the home indicator's is the keyboard.
            .onGeometryChange(for: Bool.self) {
                $0.safeAreaInsets.bottom > 120
            } action: {
                state.keyboardUp = $0
            }
            .environment(\.artAsk, screen.view.seq)
            // What the situation names is fetched before its rows show.
            .task(id: screen.view.seq) {
                if let art { await ArtAhead.fetch(ArtAhead.asks(screen), art: art) { _ in } }
            }
            // By what is shown, not by the event's number: a new situation shows once the table asks, and an ask has none.
<<<<<<< HEAD
            .onChange(of: screen.view.situation, initial: true) { state.model.open(screen.view.diorama()?.model, art: art) }
=======
            .onChange(of: screen.view.situation) { openPlace() }
            .onAppear { openPlace() }
            .onDisappear { state.model.leave() }
>>>>>>> app/rooms-in-their-own-dark
            .onChange(of: lastOpener?.id, initial: true) { _, id in turnThePage(to: id) }
            .modifier(PenAtWork(screen: screen, state: state))
            .sheet(item: $state.overlay) { overlay in
                OverlaySheet(overlay: overlay, screen: screen, words: words, art: art) { move in
                    state.overlay = nil
                    actions.send(.option(.init(number: move)))
                } say: { line in
                    state.overlay = nil
                    actions.send(.text(.init(text: line)))
                }
            }
            // The player hears of their turn when they have what it answers to (decision 46).
            .onChange(of: state.writes(screen) ? nil : screen.view.ask?.id, initial: true) { _, id in if id != nil { state.asked(screen) } }
            .onChange(of: screen.view.ask?.id, initial: true) { _, _ in askForSheet() }
            .onChange(of: screen.view.mapNotes.count, initial: true) { _, count in state.noted(count) }
            .onChange(of: state.overlay) { _, overlay in
                if overlay == .hero { askForSheet() }
            }
    }

    /// «Лист» asks the table for a fresh sheet when it is old, as /sheet does: at once when a question
    /// is open, else when the next one opens while the sheet stands open.
    private func askForSheet() {
        guard state.overlay == .hero, screen.chrome.sheetStale, screen.view.ask != nil, state.sheetAsked != screen.view.ask?.id else {
            return
        }
        state.sheetAsked = screen.view.ask?.id
        actions.send(.command(.init(name: .sheet)))
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var lastOpener: StoryLine? { screen.view.story.last { $0.beat == .plate } }

    /// A place that opens after the screen stood holds the page for a beat (scene opening J); the opener
    /// already there when the table is joined does not. When something was told since the last place,
    /// the reader turns the page (decision 34): the new place and all after it wait for the tap.
    private func turnThePage(to id: Int?) {
        defer { state.openerSeen = id }
        guard let id, lastOpener != nil, let seen = state.openerSeen, seen != id else { return }
        if state.heldFrom == nil, toldSince(seen, before: id) {
            state.heldFrom = id
            if state.page != .story { state.storyDot = true }
        } else if state.heldFrom == nil {
            openTheChapter()
        }
    }

    /// The tap on "Turn the page": the held place shows, its chapter page first; with none held it was the
    /// last page, and the title page of what follows shows.
    private func pageTurned() {
        if state.heldFrom == nil, screen.view.follows != nil {
            state.turned = true
            return
        }
        state.heldFrom = nil
        state.toFoot()
        openTheChapter()
    }

    private func openTheChapter() {
        guard let line = lastOpener else { return }
        let asks = ArtAhead.asks(screen)
        state.turning?.cancel()
        state.turning = Task { await state.open(line, asks: asks, art: art, quietly: reduceMotion) }
    }

    private func openPlace() {
        var fetch: PlaceModel.Art?
        if let art { fetch = { try await art.data($0) } }
        state.model.open(screen.view.diorama()?.model, art: fetch)
    }

    /// Whether the table told anything between the last place's line and the new one's.
    private func toldSince(_ last: Int, before id: Int) -> Bool {
        let story = screen.view.story
        guard let from = story.firstIndex(where: { $0.id == last }), let to = story.firstIndex(where: { $0.id == id }), from < to
        else { return false }
        return story[(from + 1)..<to].contains { [.narration, .speech, .words].contains($0.beat) }
    }

    @ViewBuilder private var pages: some View {
        if state.page == .people {
            PeoplePage(screen: screen, art: art) { state.overlay = .person($0) }
        } else {
            TabView(selection: $state.page) {
                StoryView(
                    screen: screen, state: state, art: art, words: words, openRoll: { state.overlay = .rolls($0) },
                    showNote: { state.show($0.fresh, on: $0.fresh.first?.split(separator: ".").first.map(String.init)) },
                    openBag: { state.overlay = .hero },
                    heldFrom: state.held(screen), bars: (state.topBarBottom, state.dockTop)
                )
                .tag(TableViewState.Page.story)
                WherePage(screen: screen, art: art, place: state.model, bars: (state.topBarBottom, state.dockTop)) { state.page = .map }
                    .tag(TableViewState.Page.place)
                MapPage(screen: screen, state: state, art: art).tag(TableViewState.Page.map)
            }
            #if os(iOS)
                .tabViewStyle(.page(indexDisplayMode: .never))
            #endif
            // The pages run edge to edge, under the bars; each scroll keeps the bars' room as its margins.
            .ignoresSafeArea(.container, edges: .vertical)
        }
    }
}

/// The top (design §7.1): leave on the left, the place or the fight's turn line in the middle,
/// Settings with its word on the right, and the developer's capsule under it while that mode is on.
struct TopBar: View {
    let chrome: Chrome
    let words: TableWords
    let actions: TableActions
    /// Over "Who's where" the player's own turn is told by the ring and the dock, and the place keeps its name here.
    var overPlace = false

    private var pill: Chrome.Pill? { chrome.fight == true && !(overPlace && chrome.pill?.mine == true) ? chrome.pill : nil }

    var body: some View {
        HStack(alignment: .top) {
            LeaveButton(words: words, leave: actions.leave)
            Spacer()
            if !title.isEmpty {
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    .foregroundStyle(pill?.mine == true ? Theme.accent : Theme.ink)
                    .padding(.horizontal, 14).frame(height: 44)
                    .tableGlass(in: Capsule())
            }
            Spacer()
            Button(action: actions.settings) {
                Label(words.settings, systemImage: "gearshape").font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12).frame(height: 44)
            }
            .glassButton(in: Capsule())
            .accessibilityIdentifier("table.settings")
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 12)
    }

    /// The fight's turn line in a fight, else the place.
    private var title: String {
        if let pill { return pill.text }
        return chrome.where ?? chrome.place?["name"]?.string ?? chrome.title
    }
}

/// The way out of the table, at the top left.
struct LeaveButton: View {
    let words: TableWords
    let leave: () -> Void

    var body: some View {
        Button(action: leave) {
            Image(systemName: "chevron.backward").font(.body.weight(.semibold)).frame(width: 44, height: 44)
        }
        .glassButton(in: Circle())
        .accessibilityLabel(words.leave)
        .accessibilityIdentifier("table.leave")
    }
}

/// The bar of four, each a mark over its word (design §7.1, spec F3): a dot on Map until the map is
/// first opened, and on Story when a question opens while the player is elsewhere.
struct BottomBar: View {
    let chrome: Chrome
    @Bindable var state: TableViewState
    let words: TableWords

    var body: some View {
        HStack(spacing: 0) {
            item(.story, .bookOpen, chrome.tabs.story, dot: state.storyDot ? words.questionWaiting : nil)
            item(.place, .landPlot, chrome.tabs.where, dot: nil)
            item(.map, .map, words.map, dot: !state.mapSeen ? words.mapUnopened : state.mapNew ? MapWords(chrome.language).newInk : nil)
            item(.people, .users, chrome.tabs.people, dot: nil)
        }
        .padding(.horizontal, 6)
        .frame(height: 56)
        .tableGlass(in: Capsule())
        .padding(.horizontal, 12)
    }

    /// `dot` is what the dot says to VoiceOver, nil for no dot.
    private func item(_ page: TableViewState.Page, _ mark: Mark, _ word: String, dot: String?) -> some View {
        Button {
            state.page = page
        } label: {
            MarkOverWord(mark: mark, word: word, dot: dot != nil)
                .foregroundStyle(state.page == page ? Theme.ink : Theme.ink2)
                .frame(maxWidth: .infinity, minHeight: 48)
                // The chosen page sits under a lens of glass, not a flat fill.
                .modifier(Lens(on: state.page == page))
        }
        .buttonStyle(PressStyle(in: Capsule(), on: .other, shrinks: false))
        .accessibilityAddTraits(state.page == page ? .isSelected : [])
        .accessibilityValue(dot ?? "")
        .accessibilityIdentifier("bar.\(mark.rawValue)")
    }
}

/// A page PR 6 to PR 8 fill: its mark and word, so the bar and the swipe already lead somewhere.
struct PlaceholderPage: View {
    let mark: Mark
    let word: String

    var body: some View {
        VStack(spacing: 12) {
            mark.image.resizable().frame(width: 40, height: 40)
            Text(word).font(Typeface.place)
        }
        .foregroundStyle(Theme.ink3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The chosen tab: a soft fill inside the bar's glass (glass on glass draws dark on a phone); nothing
/// under the others.
private struct Lens: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if on { content.background(Theme.fill2, in: Capsule()) } else { content }
    }
}
