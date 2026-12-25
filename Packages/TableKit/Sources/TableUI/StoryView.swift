import ArtCache
import Screen
import SwiftUI

/// The story: one row per line, laid out by its beat (design §7.2), anchored to the bottom so the
/// newest line and the open question stay in view. Every word is the table's.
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
    /// The player's own hand moves the story, not a new line.
    @State private var byHand = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var margins: (top: CGFloat, bottom: CGFloat) {
        guard frame.height > 0, bars.dock > 0 else { return (0, 0) }
        return (max(0, bars.top - frame.minY), max(0, frame.maxY - bars.dock + 8))
    }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(rows, id: \.key) { row in
                        StoryRow(line: row.line, look: row.look, art: art, words: words, openRoll: openRoll, openBag: openBag).id(row.key)
                            .padding(.top, row.key == rows.first?.key && row.line.picture != nil ? -(margins.top + 16) : 0)
                        ForEach(Array(notes(after: row.line.id).enumerated()), id: \.offset) { _, note in
                            NoteLine(words: MapWords(screen.chrome.language)) { showNote(note) }
                        }
                    }
                    if let preview {
                        PreviewText(text: preview).id(Self.preview)
                    } else if let waiting {
                        WaitingRow(row: waiting, words: WaitingWords(screen.chrome.language), art: art).id(Self.waiting)
                            .transition(.opacity)
                    }
                }
                // A line that lands fades in where its dots stood.
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: [rows.count, waiting == nil ? 0 : 1])
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .defaultScrollAnchor(.bottom)
            // Rows that come below a reader who has scrolled back leave the page where it is.
            .defaultScrollAnchor(state.atFoot ? .bottom : .top, for: .sizeChanges)
            .onGeometryChange(for: CGRect.self) {
                $0.frame(in: .global)
            } action: {
                frame = $0
            }
            .contentMargins(.top, margins.top, for: .scrollContent)
            .contentMargins(.bottom, margins.bottom, for: .scrollContent)
            .onScrollPhaseChange { _, phase, context in
                byHand = phase == .interacting || phase == .decelerating
                // A quick flick can leave the foot before its phase is told.
                if byHand, !storyAtFoot(context.geometry) { state.atFoot = false }
            }
            .onScrollGeometryChange(for: Bool.self, of: storyAtFoot) { _, atFoot in
                if atFoot { state.atFoot = true } else if byHand { state.atFoot = false }
            }
            // The dock grows or the keyboard comes up: the last line moves up with it, clear of the dock.
            .onChange(of: margins.bottom) { _, _ in follow(reader, in: 0.25) }
            .onChange(of: rows.count) { _, _ in follow(reader, in: 0.2) }
            .onChange(of: waiting) { _, row in
                if row != nil { follow(reader, in: 0.2) }
            }
            // The player answered: what they said, and what comes of it, is at the foot.
            .onChange(of: screen.view.fresh) { _, _ in
                state.atFoot = true
                toFoot(reader, in: 0.2)
            }
            .onChange(of: state.footAsked) { _, _ in toFoot(reader, in: 0.25) }
        }
        .accessibilityIdentifier("story")
    }

    /// The ids of the rows that have no line yet; a line's own id is 0 or more, a held one's below 0.
    private static let (preview, waiting) = (Int.max, Int.max - 1)

    /// The narration as it is written; it waits with the new place until the reader turns the page.
    private var preview: String? {
        guard heldFrom == nil, let text = screen.view.preview, !text.isEmpty else { return nil }
        return text
    }

    /// Whose line the story is held open for.
    private var waiting: WaitingScreen.Row? { heldFrom == nil ? screen.waiting?.row : nil }

    /// Keeps the foot in view for a player who stands there; one who is reading above is never pulled back.
    private func follow(_ reader: ScrollViewProxy, in seconds: Double) {
        if state.atFoot { toFoot(reader, in: seconds) }
    }

    private func toFoot(_ reader: ScrollViewProxy, in seconds: Double) {
        guard let last = preview != nil ? Self.preview : waiting != nil ? Self.waiting : rows.last?.key else { return }
        withAnimation(.easeOut(duration: seconds)) { reader.scrollTo(last, anchor: .bottom) }
    }

    /// The lines of new ink that follow a row (design §6.1).
    private func notes(after id: Int?) -> [MapNote] {
        guard let id else { return [] }
        return screen.view.mapNotes.filter { $0.after == id }
    }

    private var rows: [(key: Int, line: StoryLine, look: RowLook)] {
        var story = screen.view.story
        if let heldFrom, let at = story.firstIndex(where: { $0.id == heldFrom }) { story = Array(story[..<at]) }
        return story.enumerated().map { index, line in
            let after = index > 0 ? story[index - 1].beat : nil
            let look = RowLook(
                read: (line.id ?? .max) < screen.view.fresh, capped: line.beat == .narration && (after == .place || after == .plate))
            return (line.id ?? -index - 1, line, look)
        }
    }
}

/// Whether the story stands within a waiting row's height of its end, the dock's room under it counted.
func storyAtFoot(_ scroll: ScrollGeometry) -> Bool {
    let end = scroll.contentSize.height + scroll.contentInsets.bottom
    return end - (scroll.contentOffset.y + scroll.containerSize.height) < 44
}

/// How a row is drawn, apart from what it says: read before the last answer, or the first paragraph of a place.
struct RowLook: Equatable {
    /// Read before the player last answered: narration drops to `ink-2`.
    var read: Bool
    /// The first narration after a place or its opener takes the drop cap (design §7.2).
    var capped: Bool
}

/// One line of the story.
struct StoryRow: View {
    let line: StoryLine
    let look: RowLook
    let art: ArtCache?
    let words: TableWords
    let openRoll: ([String]) -> Void
    let openBag: () -> Void

    var body: some View {
        switch line.beat {
        case .narration where look.capped && line.text.first?.isLetter == true:
            VStack(alignment: .leading, spacing: 6) {
                DropCapParagraph(text: line.text, read: look.read)
                if !line.rolls.isEmpty { RolledLine(ids: line.rolls, words: words, open: openRoll) }
            }
            .padding(.top, 4)
        case .narration:
            told(Text(line.text).font(Typeface.narration).foregroundStyle(look.read ? Theme.ink2 : Theme.ink))
        case .speech, .words:
            speech
        case .act:
            told(Text(line.text).font(.subheadline).foregroundStyle(Theme.ink2))
        case .fact where line.found == true:
            FoundLine(text: line.text, open: openBag)
        case .fact:
            told(Text(line.text).font(Typeface.finePrint).foregroundStyle(Theme.ink2))
        case .place:
            Text(line.text.uppercased()).font(.caption.weight(.semibold)).kerning(1).foregroundStyle(Theme.ink3)
        case .plate:
            Opener(name: line.text, picture: line.picture, look: line.look, art: art)
        case .info:
            info
        case .end:
            Text(line.text).font(Typeface.narration.italic()).foregroundStyle(Theme.ink2).frame(maxWidth: .infinity)
        }
    }

    /// The row's text, then the roll tokens it tells.
    private func told(_ text: Text) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            text.lineSpacing(Typeface.narrationSpacing).fixedSize(horizontal: false, vertical: true)
            if !line.rolls.isEmpty { RolledLine(ids: line.rolls, words: words, open: openRoll) }
        }
    }

    /// A 28 face and the name over the words (design §7.2); the same speaker again keeps the face's room.
    private var speech: some View {
        HStack(alignment: .top, spacing: 10) {
            if line.cont == true {
                Color.clear.frame(width: 28, height: 1)
            } else {
                // The line where the reader meets this person starts with their face, larger (design §7.2).
                Portrait(handle: line.person, name: line.who ?? "", size: line.meets ? 44 : 28, art: art).padding(.top, 2)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                if line.cont != true, let who = line.who {
                    Text(line.to.map { "\(who) → \($0)" } ?? who).font(.footnote.weight(.semibold))
                        .foregroundStyle(line.beat == .words ? Theme.accent : Theme.ink2)
                }
                told(Text(line.text).font(Typeface.narration).foregroundStyle(look.read ? Theme.ink2 : Theme.ink))
            }
        }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title = line.title { Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink3) }
            Text(line.text).font(.callout).foregroundStyle(Theme.ink)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.rule))
    }
}

/// "What was rolled" (design §7.2, decision 35): one quiet line under a told line that had rolls, the
/// die and the words in `ink-3`; a tap opens every roll of the line, each named "Roll no. 11". The
/// record still cites each roll by its id (Rule 4).
struct RolledLine: View {
    let ids: [String]
    let words: TableWords
    let open: ([String]) -> Void

    var body: some View {
        Button {
            open(ids)
        } label: {
            HStack(spacing: 5) {
                Mark.dice5.image.resizable().frame(width: 13, height: 13)
                Text(words.whatRolled).font(.caption)
            }
            .foregroundStyle(Theme.ink3)
            .frame(minHeight: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(words.whatRolled)
        .accessibilityValue(ids.map(words.roll).joined(separator: ", "))
    }
}

/// A new place's picture, full width, its name lettered on it; the title page when the picture does
/// not come (spec E2): never an empty frame.
struct Opener: View {
    let name: String
    let picture: PlacePicture?
    let look: String?
    let art: ArtCache?
    @State private var image: CGImage?
    @Environment(\.artAsk) private var ask

    /// The title page, when the place has no picture: a rule, the name large, room around it.
    private var titlePage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Rectangle().fill(Theme.accent).frame(width: 36, height: 2)
            Text(name).font(Typeface.place).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            if let look { Text(look).font(Typeface.line).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 28)
        .padding(.bottom, 8)
        .accessibilityAddTraits(.isHeader)
    }

    var body: some View {
        Group {
            if let image {
                plate(image)
            } else {
                titlePage
            }
        }
        .task(id: "\(picture?.art ?? "")#\(ask)") {
            guard let art, let path = picture?.art, image == nil else { return }
            image = try? await art.image(path, pixels: ArtAhead.openerPixels)
        }
    }

    /// Full bleed: the picture cropped around its focus, min(4:3 of the width, 70% of the screen) high,
    /// a scrim, the name in white at the bottom left (design §7.2).
    private func plate(_ image: CGImage) -> some View {
        GeometryReader { space in
            let height = space.size.height
            let scale = max(space.size.width / CGFloat(image.width), height / CGFloat(image.height))
            let (width, tall) = (CGFloat(image.width) * scale, CGFloat(image.height) * scale)
            let x = min(0, max(space.size.width - width, space.size.width / 2 - width * (picture?.focusX ?? 0.5)))
            let y = min(0, max(height - tall, height / 2 - tall * (picture?.focusY ?? 0.5)))
            ZStack(alignment: .bottomLeading) {
                Image(decorative: image, scale: 1).resizable().frame(width: width, height: tall).offset(x: x, y: y)
                    .frame(width: space.size.width, height: height, alignment: .topLeading)
                    .visualEffect { content, proxy in
                        // Parallax: half speed as the story scrolls up; pulled down, the picture stretches
                        // from its bottom edge to fill the room above it.
                        let top = proxy.frame(in: .scrollView(axis: .vertical)).minY
                        let stretch = top > 0 ? 1 + top / max(proxy.size.height, 1) : 1
                        return content.offset(y: top < 0 ? -top / 2 : 0).scaleEffect(stretch, anchor: .bottom)
                    }
                    // Clipped at the sides and the bottom only, so a stretch can rise above the plate.
                    .mask(Rectangle().padding(.top, -2_000))
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                Text(name).font(Typeface.place).foregroundStyle(.white).padding(20)
            }
        }
        .aspectRatio(4 / 3, contentMode: .fit)
        .frame(maxHeight: 560)
        .padding(.horizontal, -24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, picture?.shows].compactMap(\.self).joined(separator: ". "))
        .accessibilityAddTraits(.isHeader)
    }
}

/// "New ink on the map." with «Показать» (design §6.1).
struct NoteLine: View {
    let words: MapWords
    let show: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Mark.map.image.resizable().frame(width: 18, height: 18).foregroundStyle(Theme.mapInk)
            Text(words.newInk).font(.subheadline).foregroundStyle(Theme.ink2)
            Button(words.show, action: show).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                .accessibilityIdentifier("story.showNote")
        }
    }
}
