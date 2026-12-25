import ArtCache
import Screen
import SwiftUI

/// One line of the story.
struct StoryRow: View {
    let line: StoryLine
    let look: RowLook
    /// The row's words as the pen writes them; nil for a row that landed whole.
    let ink: Ink?
    /// The pen is still at it: what stands under the words waits for the last of them.
    let writing: Bool
    let art: ArtCache?
    let words: TableWords
    let openRoll: ([String]) -> Void
    let openBag: () -> Void

    var body: some View {
        switch line.beat {
        case .narration where look.capped && line.text.first?.isLetter == true:
            VStack(alignment: .leading, spacing: 6) {
                DropCapParagraph(text: line.text, read: look.read, ink: ink)
                rolled
            }
            .padding(.top, 4)
        case .narration:
            told(InkText(text: line.text, ink: ink).font(Typeface.narration).foregroundStyle(look.read ? Theme.ink2 : Theme.ink))
        case .speech, .words:
            speech
        case .act:
            told(InkText(text: line.text, ink: ink).font(.subheadline).foregroundStyle(Theme.ink2))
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
    private func told(_ text: some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            text.lineSpacing(Typeface.narrationSpacing).fixedSize(horizontal: false, vertical: true)
            rolled
        }
    }

    @ViewBuilder private var rolled: some View {
        if !line.rolls.isEmpty { RolledLine(ids: line.rolls, words: words, open: openRoll).opacity(writing ? 0 : 1) }
    }

    /// A 28 face and the name over the words (design §7.2). The player's own words stand at the trailing
    /// edge on a quiet ground, their face outermost, as in a messenger (decisions 44, 45). The ground
    /// reaches no further than where the others' words begin; the lines in it still start at the left.
    @ViewBuilder private var speech: some View {
        if line.beat == .words {
            HStack(alignment: .top, spacing: 10) {
                Spacer(minLength: 28)
                VStack(alignment: .trailing, spacing: 4) {
                    name
                    said.padding(.horizontal, 12).padding(.vertical, 8).background(Theme.fill, in: Self.ground)
                }
                face
            }
        } else {
            HStack(alignment: .top, spacing: 10) {
                face
                VStack(alignment: .leading, spacing: 4) {
                    name
                    said
                }
            }
        }
    }

    /// The same speaker again keeps the face's room.
    @ViewBuilder private var face: some View {
        if line.cont == true {
            Color.clear.frame(width: 28, height: 1)
        } else {
            // The line where the reader meets this person starts with their face, larger (design §7.2).
            Portrait(handle: line.person, name: line.who ?? "", size: line.meets ? 44 : 28, art: art).padding(.top, 2)
                .accessibilityHidden(true)
        }
    }

    /// The corner by the face is tighter, so the ground reads as that face's.
    private static let ground = UnevenRoundedRectangle(
        topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 20, topTrailingRadius: 6)

    @ViewBuilder private var name: some View {
        if line.cont != true, let who = line.who {
            Text(line.to.map { "\(who) → \($0)" } ?? who).font(.footnote.weight(.semibold))
                .foregroundStyle(line.beat == .words ? Theme.accent : Theme.ink2)
        }
    }

    private var said: some View {
        told(InkText(text: line.text, ink: ink).font(Typeface.narration).foregroundStyle(look.read ? Theme.ink2 : Theme.ink))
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
