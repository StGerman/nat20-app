import ArtCache
import Screen
import SwiftUI

/// "Against you" (design §7.2, decision 42): the story's stop before a fight, between two hairlines.
/// The foes by the place they stand at, and who goes first. It stays in the story afterwards.
struct FightOpeningRow: View {
    let fight: FightOpening
    let words: FightWords
    let art: ArtCache?
    /// Told before the player last answered: it stands back with the lines around it.
    let read: Bool

    /// A face is 36; each one after the first at a place shows 24 of it.
    private static let (face, step) = (CGFloat(36), CGFloat(24))
    /// More than this at one place are told by their names alone.
    private static let faces = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // No foes yet: the table shows a moment later who came with the fight.
            if !fight.foes.isEmpty {
                Text(words.against).font(Typeface.heading).foregroundStyle(read ? Theme.ink2 : Theme.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(fight.foes, id: \.each.first?.handle) { foes in row(foes) }
            Text(words.first(fight.first)).font(.subheadline).foregroundStyle(Theme.ink2)
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { hairline }
        .overlay(alignment: .bottom) { hairline }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("story.fight")
    }

    private var hairline: some View { Rectangle().fill(Theme.rule).frame(height: 1) }

    /// The faces take the same width in every row, so the names stand in one column.
    private var facesWidth: CGFloat {
        let most = min(Self.faces, fight.foes.map(\.each.count).max() ?? 1)
        return Self.face + CGFloat(most - 1) * Self.step
    }

    /// Each foe under their own name: a face the table has no picture for shows that name's initial.
    func portraits(_ foes: FightOpening.Foes) -> [Portrait] {
        foes.each.prefix(Self.faces).map { Portrait(handle: $0.handle, name: $0.name, size: Self.face, art: art) }
    }

    private func row(_ foes: FightOpening.Foes) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: Self.step - Self.face) {
                ForEach(portraits(foes), id: \.handle) { face in
                    face.background { Circle().fill(Theme.ground).padding(-2) }
                }
            }
            .frame(width: facesWidth, alignment: .leading)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(foes.names).font(.subheadline.weight(.semibold)).foregroundStyle(read ? Theme.ink2 : Theme.ink)
                if let spot = foes.spot { Text(words.place(spot)).font(.footnote).foregroundStyle(Theme.ink2) }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
