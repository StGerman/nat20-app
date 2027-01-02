import Screen
import SwiftUI

/// What lies flat on the ground under the tokens: how far the player can still walk, the ways taken to a mark,
/// and the marks themselves, what is heard or seen there (nat20-table decision 0171).
struct PlaceRing: View {
    let diorama: Diorama
    let eye: Eye
    let yard: Yard
    let words: PlaceWords

    var body: some View {
        ZStack(alignment: .topLeading) {
            Group {
                if diorama.walk > 0, let you = diorama.you {
                    let ring = circle(you.lies, diorama.walk)
                    ring.fill(Theme.accent.opacity(0.07))
                    ring.stroke(Theme.ground.opacity(0.7), style: StrokeStyle(lineWidth: 4, dash: [7, 5]))
                    ring.stroke(Theme.accent, style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                }
                ForEach(diorama.tokens.filter { $0.way != nil }, id: \.handle) { way($0) }
            }
            .accessibilityHidden(true)
            ForEach(diorama.signs, id: \.id) { sign($0) }
        }
    }

    private func circle(_ middle: GroundSpot, _ feet: Double) -> Path {
        Path { path in
            path.addLines(
                (0..<96).map { turn in
                    let angle = Double(turn) * .pi / 48
                    return eye.point(GroundSpot(east: middle.east + sin(angle) * feet, north: middle.north + cos(angle) * feet))
                })
            path.closeSubpath()
        }
    }

    @ViewBuilder private func way(_ token: Diorama.Token) -> some View {
        if let way = token.way {
            let (from, disc) = (eye.point(way), eye.disc(token.lies))
            let color = token.side.rim.opacity(0.75)
            YardDrawing.dashes(from: from, to: CGPoint(x: disc.x, y: disc.y), rim: disc.height)
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 6]))
            Ellipse().strokeBorder(color, style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                .frame(width: 12, height: 12 * disc.height / disc.width).position(from)
        }
    }

    private func sign(_ sign: Diorama.Sign) -> some View {
        let mark = yard.marks?.first { $0.handle == sign.id }
        return drawn(sign)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(mark.map(words.table.sign) ?? sign.name)
            .accessibilityValue(mark.map { words.table.whereFrom(yard.me, x: $0.x, y: $0.y, reach: 0) } ?? "")
            .accessibilityIdentifier("where.mark.\(sign.id)")
            .position(eye.point(sign.at))
    }

    @ViewBuilder private func drawn(_ sign: Diorama.Sign) -> some View {
        if sign.kind == .place {
            Circle().fill(Theme.ink3).overlay(Circle().stroke(Theme.ground, lineWidth: 1)).frame(width: 7, height: 7)
        } else {
            (sign.kind == .heard ? Mark.audioLines : Mark.picture).image.resizable().scaledToFit()
                .frame(width: 20, height: 20).frame(width: 36, height: 36)
                .foregroundStyle(Theme.mapInk)
                .background(Theme.ground.opacity(0.78), in: Circle())
                .overlay(Circle().strokeBorder(Theme.mapInk, style: StrokeStyle(lineWidth: 2, dash: [4, 3])))
        }
    }
}
