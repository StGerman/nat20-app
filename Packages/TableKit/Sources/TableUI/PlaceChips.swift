import Screen
import SwiftUI

/// Everyone standing outside the view, by name at the edge they are past: an arrow, the names and the feet to
/// the nearest (docs/who-is-where-design.md §3, rule W4). A tap goes there.
struct PlaceChips: View {
    let posted: [Diorama.Posted]
    let words: PlaceWords
    let size: CGFloat
    let go: (GroundSpot) -> Void

    /// How wide a chip with these words is, and how high with one row of them.
    static func width(_ words: CGFloat, foe: Bool, _ size: CGFloat) -> CGFloat { words + size + 28 + (foe ? size + 4 : 0) }
    static func row(_ size: CGFloat) -> CGFloat { max(32, size * 1.25 + 12) }

    var body: some View {
        ForEach(posted, id: \.chip.handles) { chip($0.chip, $0.box) }
    }

    private func chip(_ chip: Diorama.Chip, _ box: CGRect) -> some View {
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
            .frame(width: box.width, height: box.height)
        }
        .glassButton(in: Capsule())
        .position(x: box.midX, y: box.midY)
        .accessibilityIdentifier("where.chip.\(chip.way)")
    }
}
