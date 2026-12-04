import ArtCache
import Screen
import SwiftUI

/// The story: one row per line, laid out by its beat (design §7.2), anchored to the bottom so the
/// newest line and the open question stay in view. Every word is the table's.
struct StoryView: View {
    let screen: Screen
    let art: ArtCache?
    let words: TableWords
    let openRoll: (String) -> Void

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(rows, id: \.key) { row in
                        StoryRow(line: row.line, read: row.read, art: art, words: words, openRoll: openRoll).id(row.key)
                    }
                    if let preview = screen.view.preview, !preview.isEmpty {
                        Text(preview).font(Typeface.narration).foregroundStyle(Theme.ink3).id("preview")
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .defaultScrollAnchor(.bottom)
            .onChange(of: rows.count) { _, _ in
                withAnimation(.easeOut(duration: 0.2)) { reader.scrollTo(rows.last?.key, anchor: .bottom) }
            }
        }
        .accessibilityIdentifier("story")
    }

    private var rows: [(key: Int, line: StoryLine, read: Bool)] {
        screen.view.story.enumerated().map { index, line in
            (line.id ?? -index - 1, line, (line.id ?? .max) < screen.view.fresh)
        }
    }
}

/// One line of the story.
struct StoryRow: View {
    let line: StoryLine
    /// Read before the player last answered: narration drops to `ink-2`.
    let read: Bool
    let art: ArtCache?
    let words: TableWords
    let openRoll: (String) -> Void

    var body: some View {
        switch line.beat {
        case .narration:
            told(Text(line.text).font(Typeface.narration).foregroundStyle(read ? Theme.ink2 : Theme.ink))
        case .speech, .words:
            speech
        case .act:
            told(Text(line.text).font(.subheadline).foregroundStyle(Theme.ink2))
        case .fact:
            told(Text(line.text).font(Typeface.finePrint).foregroundStyle(Theme.ink2))
        case .place:
            Text(line.text.uppercased()).font(.caption.weight(.semibold)).kerning(1).foregroundStyle(Theme.ink3)
        case .plate:
            Opener(name: line.text, path: line.title.map { "plates/\($0)" }, art: art)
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
            if !line.rolls.isEmpty { RollTokens(ids: line.rolls, words: words, open: openRoll) }
        }
    }

    private var speech: some View {
        VStack(alignment: .leading, spacing: 4) {
            if line.cont != true, let who = line.who {
                Text(line.to.map { "\(who) → \($0)" } ?? who).font(.footnote.weight(.semibold))
                    .foregroundStyle(line.beat == .words ? Theme.accent : Theme.ink2)
            }
            told(Text(line.text).font(Typeface.narration).foregroundStyle(read ? Theme.ink2 : Theme.ink))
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

/// "Roll no. 11": a tap shows what was rolled and by whom.
struct RollTokens: View {
    let ids: [String]
    let words: TableWords
    let open: (String) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(ids, id: \.self) { id in
                Button(words.roll(id)) { open(id) }
                    .font(Typeface.finePrint)
                    .foregroundStyle(Theme.accent)
                    .buttonStyle(.plain)
            }
        }
    }
}

/// A new place's picture, full width, its name lettered on it; the title page when the picture does
/// not come (spec E2): never an empty frame.
struct Opener: View {
    let name: String
    let path: String?
    let art: ArtCache?
    @State private var picture: CGImage?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let picture {
                Image(decorative: picture, scale: 1).resizable().scaledToFill()
                    .frame(maxWidth: .infinity).frame(height: 300).clipped()
                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                Text(name).font(Typeface.place).foregroundStyle(.white).padding(16)
            } else {
                Text(name).font(Typeface.place).foregroundStyle(Theme.ink).padding(.vertical, 24)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: picture == nil ? 0 : 14))
        .padding(.horizontal, picture == nil ? 0 : -8)
        .task(id: path) {
            guard let art, let path, picture == nil else { return }
            picture = try? await art.image(path, pixels: 1_400)
        }
    }
}
