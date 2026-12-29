import Screen
import SwiftUI

/// What is heard or seen at a place of the yard, who minds it and who went to it (nat20-table decision
/// 0171, design §7.3). Nothing here moves: the arrow and the line say it standing still.
extension YardDrawing {
    /// A sound or a sight: a dashed ring in the map's ink, so it reads as no real thing, and its name.
    @ViewBuilder func sign(_ mark: YardMark) -> some View {
        let size = 3.6 * marks
        (mark.heard ? Mark.audioLines : Mark.picture).image.resizable().scaledToFit()
            .frame(width: size * 0.53, height: size * 0.53)
            .frame(width: size, height: size)
            .foregroundStyle(Theme.mapInk)
            .background(Theme.ground.opacity(0.78), in: Circle())
            .overlay(Circle().strokeBorder(Theme.mapInk, style: StrokeStyle(lineWidth: 2, dash: [4, 3])))
            .position(at(mark.x, mark.y))
            .accessibilityElement()
            .accessibilityLabel(TableWords(language).sign(mark))
            .accessibilityValue(TableWords(language).whereFrom(yard.me, x: mark.x, y: mark.y, reach: 0))
            .accessibilityIdentifier("where.mark.\(mark.handle)")
        label(
            mark.label, of: (mark.x, mark.y), text: mark.name, color: Theme.mapInk, font: .system(size: nameSize, weight: .semibold))
    }

    /// The way a token took to a mark: dashes from the open ring where it set out to the rim of its
    /// face, never under a face that has no picture yet.
    @ViewBuilder func wayTaken(_ token: YardToken) -> some View {
        if let way = token.way {
            let from = at(way.x, way.y)
            let color = ring(token.cls).opacity(0.75)
            Self.dashes(from: from, to: at(token.x, token.y), rim: face / 2)
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 6]))
                .accessibilityHidden(true)
            Circle().strokeBorder(color, style: StrokeStyle(lineWidth: 2, dash: [3, 3])).frame(width: 12, height: 12).position(from)
                .accessibilityHidden(true)
        }
    }

    /// The line from `from` to the rim around `to`; nothing for one who hardly left.
    static func dashes(from: CGPoint, to: CGPoint, rim: CGFloat) -> Path {
        let (dx, dy) = (to.x - from.x, to.y - from.y)
        let length = (dx * dx + dy * dy).squareRoot()
        guard length > rim else { return Path() }
        let part = (length - rim) / length
        return Path { path in
            path.move(to: from)
            path.addLine(to: CGPoint(x: from.x + dx * part, y: from.y + dy * part))
        }
    }
}

/// A filled arrow on a token's rim, in the ring's colour, pointing at the mark the token minds.
struct HeedArrow: View {
    let heed: Heed
    /// From the token's middle to its rim, in points.
    let rim: CGFloat
    let color: Color

    var body: some View {
        let arrow = Self.path(heed, rim: rim)
        ZStack {
            arrow.fill(color)
            arrow.stroke(Theme.ground, style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
        }
        .frame(width: rim * 4, height: rim * 4)
        .accessibilityHidden(true)
    }

    /// The arrow in a square four rims wide, the token's middle at its centre: half as wide as the
    /// token, its foot under the ring, its tip less than a third of the token past it.
    static func path(_ heed: Heed, rim: CGFloat) -> Path {
        let (dx, dy) = (CGFloat(heed.dx), CGFloat(heed.dy))
        func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
            CGPoint(x: rim * (2 + dx * along - dy * across), y: rim * (2 + dy * along + dx * across))
        }
        return Path { path in
            path.move(to: point(0.95, -0.5))
            path.addLine(to: point(1.63, 0))
            path.addLine(to: point(0.95, 0.5))
            path.closeSubpath()
        }
    }
}

extension TableWords {
    private var russian: Bool { rollNo.hasPrefix("Бросок") }

    /// A mark, for VoiceOver: whether it is heard or seen, and what; where is its value.
    func sign(_ mark: YardMark) -> String {
        if russian { return mark.heard ? "Звук: \(mark.name)" : "Видно: \(mark.name)" }
        return mark.heard ? "Sound: \(mark.name)" : "Seen: \(mark.name)"
    }

    /// Where someone stands and what they mind, for VoiceOver: what the place on the plan, the arrow
    /// and the line say to the eye. The place first, so its feet are not read as from the mark (Vera).
    func onTheYard(_ token: YardToken, from hero: YardToken, reach: Double) -> String {
        let place = token.cls == "me" ? "" : whereFrom(hero, x: token.x, y: token.y, reach: reach)
        return [place, minds(token)].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private func minds(_ token: YardToken) -> String {
        if let heed = token.heed, token.way?.mark != heed.mark {
            return russian ? "смотрит туда, где \(heed.mark)" : "turned toward: \(heed.mark)"
        }
        guard let way = token.way else { return "" }
        if token.heed == nil { return russian ? "стоит там, где \(way.mark)" : "standing by: \(way.mark)" }
        return russian ? "уже там, где \(way.mark)" : "went to: \(way.mark)"
    }
}
