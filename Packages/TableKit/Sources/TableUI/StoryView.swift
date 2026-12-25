import ArtCache
import Screen
import SwiftUI

/// The story: one row per line, laid out by its beat (design §7.2). The page follows new rows until the
/// first unread one stands at its top, and then waits for the reader (decision 41); the pen writes each
/// row out once it stands there (decision 46). Every word is the table's.
struct StoryView: View {
    let screen: Screen
    let state: TableViewState
    let art: ArtCache?
    let words: TableWords
    let openRoll: ([String]) -> Void
    /// «Показать» on a line of new ink: the map opens at the note.
    let showNote: (MapNote) -> Void
    /// A tap on what came into the pack: «Лист» opens on the bag.
    let openBag: () -> Void
    /// A new place waiting for the reader to turn the page (decision 34): its line and all after it wait.
    var heldFrom: Int?
    /// Where the top bar ends and the dock begins, in the window: the text keeps clear of the bars at
    /// either end (the keyboard's room too, as the dock rides on it), and the first place's picture
    /// rises into the top bar's.
    var bars: (top: CGFloat, dock: CGFloat) = (0, 0)
    @State private var frame: CGRect = .zero
    @State private var layout = StoryLayout()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The text's own space, so a row's place in it does not change as the page moves.
    nonisolated private static let space = "story"

    private var margins: (top: CGFloat, bottom: CGFloat) {
        guard frame.height > 0, bars.dock > 0 else { return (0, 0) }
        return (max(0, bars.top - frame.minY) + 8, max(0, frame.maxY - bars.dock) + 8)
    }

    var body: some View {
        let items = items
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(items) { item in
                        row(item)
                            .padding(.top, item.id == items.first?.id && item.picture ? -(margins.top + 16) : 0)
                            .onGeometryChange(for: Reading.Span.self) {
                                let place = $0.frame(in: .named(Self.space))
                                return Reading.Span(top: place.minY, foot: place.maxY)
                            } action: {
                                layout.spans[item.id] = $0
                                read(items, reader)
                            }
                    }
                }
                // A line that lands fades in where its dots stood.
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: items.map(\.id))
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .contentShape(Rectangle())
                .simultaneousGesture(TapGesture().onEnded { state.hurry() })
                .coordinateSpace(.named(Self.space))
            }
            // A short story stands on the dock; a long one opens where `read` puts it, and rows that
            // come below leave the page where it is.
            .defaultScrollAnchor(.bottom, for: .alignment)
            .defaultScrollAnchor(.top, for: .initialOffset)
            .defaultScrollAnchor(.top, for: .sizeChanges)
            .onGeometryChange(for: CGRect.self) {
                $0.frame(in: .global)
            } action: {
                frame = $0
            }
            .contentMargins(.top, margins.top, for: .scrollContent)
            .contentMargins(.bottom, margins.bottom, for: .scrollContent)
            .onScrollGeometryChange(for: StoryLayout.Place.self, of: StoryLayout.Place.init) { _, place in
                layout.place = place
                read(items, reader)
            }
            .onScrollPhaseChange { _, phase in
                switch phase {
                case .interacting:
                    state.reading.taken()
                case .idle:
                    state.reading.released()
                    read(items, reader)
                default: break
                }
            }
            // The player answered: what they said, and what comes of it, is what they read next.
            .onChange(of: screen.view.fresh, initial: true) { _, fresh in
                state.reading.answered(fresh, after: items.firstIndex { ($0.line ?? -1) >= fresh } ?? items.count { $0.told })
                read(items, reader)
            }
            .onChange(of: state.footAsked) { _, _ in read(items, reader) }
            .onChange(of: state.pen.stage) { _, _ in read(items, reader) }
            // The page of a new chapter has gone: the words under it may come.
            .onChange(of: state.opening == nil) { _, _ in read(items, reader) }
            .onChange(of: state.turnAsked) { _, _ in
                let step = state.reading.turn { layout.span(items, $0) }
                if let step { go(step, items, reader) } else { read(items, reader) }
            }
        }
        .accessibilityIdentifier("story")
    }

    /// What the pen has come to, then the row held open for whoever comes next.
    private var items: [StoryItem] {
        let told = StoryItem.all(screen, heldFrom: heldFrom)
        guard !state.pen.writes(told), heldFrom == nil, let row = screen.waiting?.row else { return state.pen.page(told) }
        return state.pen.page(told) + [.waiting(row)]
    }

    /// Notes what of the story has been read, moves the page where it goes next, and lets the pen write
    /// once the page stands there.
    private func read(_ items: [StoryItem], _ reader: ScrollViewProxy) {
        // Until the bars are measured and their room is in the page, rows under the dock would count as read.
        guard layout.place.holds(margins) else { return }
        if layout.opened == nil { state.reading.opened() }
        let opened = layout.opened ?? .now
        if !items.isEmpty { layout.opened = opened }
        // A row counts as told once it is written: until then it can't have been read.
        let writing = state.pen.stage != .still
        let told = items.count { $0.told && !(writing && $0.id == state.pen.last) }
        let rows = Reading.Rows(told: told, writing: writing || items.last?.script != nil && items.count > told, more: items.count > told) {
            layout.span(items, $0)
        }
        let page = layout.place.page(in: frame.height)
        let step = state.reading.laid(page, rows)
        if told == 0 || rows.span(told - 1) != nil || state.stand.waits { state.told(upTo: screen.view.story.last?.id) }
        if state.pen.stage == .awaits, state.opening == nil, let row = rows.span(told), page.shows(row) { state.write() }
        // The story opens at its place, and does not run there while the table tells it from the start.
        if let step { go(step, items, reader, gliding: opened.duration(to: .now) >= .seconds(1)) }
    }

    /// The page glides, slow at both ends, and a new way joins the one it is on (decision 46).
    private func go(_ step: Reading.Step, _ items: [StoryItem], _ reader: ScrollViewProxy, gliding: Bool = true) {
        guard let last = items.last?.id else { return }
        withAnimation(gliding && !reduceMotion ? .smooth(duration: 0.45) : nil) {
            switch step {
            case .row(let index): reader.scrollTo(items.indices.contains(index) ? items[index].id : last, anchor: .top)
            case .part(let index, let part): reader.scrollTo(items[index].id, anchor: UnitPoint(x: 0.5, y: part))
            case .foot: reader.scrollTo(last, anchor: .bottom)
            }
        }
    }

    @ViewBuilder private func row(_ item: StoryItem) -> some View {
        switch item {
        case .line(let line, let look, _):
            let (ink, current) = (state.pen.inks[item.id], item.id == state.pen.last && state.pen.stage != .still)
            StoryRow(
                line: line, look: look, ink: ink, writing: current || look.coming, art: art, words: words, openRoll: openRoll,
                openBag: openBag
            )
            // A row whose words can't come yet shows nothing of itself: no face with no word beside it.
            .opacity(current && state.pen.stage == .awaits ? 0 : 1)
            .animation(.easeOut(duration: 0.2), value: state.pen.stage == .awaits)
        case .note(let note, _):
            NoteLine(words: MapWords(screen.chrome.language)) { showNote(note) }
        case .fight(let fight, let read, _):
            FightOpeningRow(fight: fight, words: FightWords(screen.chrome.language), art: art, read: read)
        case .waiting(let who):
            WaitingRow(row: who, words: WaitingWords(screen.chrome.language), art: art).transition(.opacity)
        }
    }
}

/// Where the rows and the page stand, as they were last laid out. Drawing never reads it, so a scroll
/// redraws nothing.
@MainActor
final class StoryLayout {
    /// The scroll as the system tells it: the bars' room is part of the insets, and so is the empty room
    /// over a story shorter than the page.
    struct Place: Equatable {
        var offset: CGFloat = 0
        var content: CGFloat = 0
        var top: CGFloat = 0
        var bottom: CGFloat = 0

        /// `height` is the whole scroll view's: the system's `containerSize` leaves the insets out.
        func page(in height: CGFloat) -> Reading.Page { .init(top: offset + top, foot: offset + height - bottom, end: content) }

        /// The bars' room is measured, and the system has it.
        func holds(_ margins: (top: CGFloat, bottom: CGFloat)) -> Bool {
            margins.bottom > 0 && top > margins.top - 1 && bottom > margins.bottom - 1
        }
    }

    var spans: [StoryItem.Key: Reading.Span] = [:]
    var place = Place()
    /// When the first rows were put at their place.
    var opened: ContinuousClock.Instant?

    func span(_ items: [StoryItem], _ index: Int) -> Reading.Span? {
        items.indices.contains(index) ? spans[items[index].id] : nil
    }
}

extension StoryLayout.Place {
    init(_ scroll: ScrollGeometry) {
        self.init(
            offset: scroll.contentOffset.y, content: scroll.contentSize.height, top: scroll.contentInsets.top,
            bottom: scroll.contentInsets.bottom)
    }
}
