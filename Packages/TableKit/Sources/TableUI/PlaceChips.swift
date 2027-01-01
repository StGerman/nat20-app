import Screen
import SwiftUI

/// Everyone standing outside the view, by name at the edge they are past: an arrow, the names and the feet to
/// the nearest (docs/who-is-where-design.md §3, rule W4). A tap goes there.
struct PlaceChips: View {
    let chips: [Diorama.Chip]
    let words: PlaceWords
    let size: CGFloat
    let go: (GroundSpot) -> Void

    /// The edge of the page for each eighth of a turn, clockwise from straight up.
    private static let edges: [Alignment] = [
        .top, .topTrailing, .trailing, .bottomTrailing, .bottom, .bottomLeading, .leading, .topLeading,
    ]

    var body: some View {
        ZStack {
            ForEach(Array(Self.edges.enumerated()), id: \.offset) { way, edge in
                let here = chips.filter { $0.way == way }
                VStack(alignment: edge.horizontal, spacing: 4) {
                    ForEach(here, id: \.handles) { chip($0) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: edge)
            }
        }
        .padding(8)
    }

    private func chip(_ chip: Diorama.Chip) -> some View {
        Button {
            go(chip.to)
        } label: {
            HStack(spacing: 4) {
                Mark.arrowLeft.image.resizable().frame(width: size + 2, height: size + 2)
                    .rotationEffect(.degrees(Double(chip.way - 6) * 45))
                if chip.side == .foe { Mark.swords.image.resizable().frame(width: size, height: size) }
                Text(words.chip(chip)).font(.system(size: size, weight: .semibold)).multilineTextAlignment(.leading)
            }
            .foregroundStyle(chip.side == .foe ? Theme.harm : Theme.ink)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(minHeight: 32)
        }
        .glassButton(in: Capsule())
        .accessibilityIdentifier("where.chip.\(chip.way)")
    }
}
