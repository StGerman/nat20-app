import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// Who stands outside the view, by name at the page's edge (docs/who-is-where-design.md §3, rule W4).
extension Diorama {
    /// Those standing outside the view, by name at the edge.
    public struct Chip: Equatable, Sendable {
        /// An eighth of a turn each, clockwise from straight up the page.
        public var way: Int
        public var handles: [String]
        /// "Goblin 1, 2": one word for those who differ only by number.
        public var names: String
        public var side: Side
        /// To the nearest of them.
        public var feet: Int
        /// Where a tap on the chip goes.
        public var to: GroundSpot
    }

    /// One chip for those of a side who lie the same way, the nearest first. Everyone standing is either
    /// whole in the view or on a chip (rule W4); the player is not standing when down, and is named all the same.
    public func chips(from eye: Eye) -> [Chip] {
        let out = tokens.filter { ($0.standing || $0.side == .you) && !whole($0, from: eye) }
            .sorted { ($0.feet, $0.handle) < ($1.feet, $1.handle) }
        var groups: [(way: Int, side: Side, tokens: [Token])] = []
        for token in out {
            let way = eye.way(to: token.lies)
            if let at = groups.firstIndex(where: { $0.way == way && $0.side == token.side }) {
                groups[at].tokens.append(token)
            } else {
                groups.append((way, token.side, [token]))
            }
        }
        return groups.map { way, side, tokens in
            let count = Double(tokens.count)
            let middle = GroundSpot(
                east: tokens.reduce(0) { $0 + $1.lies.east } / count, north: tokens.reduce(0) { $0 + $1.lies.north } / count)
            return Chip(
                way: way, handles: tokens.map(\.handle), names: crowd(tokens.map(\.name)), side: side, feet: tokens[0].feet, to: middle)
        }
    }

    /// A chip and where it stands on the page.
    public struct Posted: Equatable, Sendable {
        public var chip: Chip
        public var box: CGRect
    }

    /// The chips at their edges, the nearest first: one that would lie over another, or over what the page
    /// `keeps` there, steps a row towards the middle. A chip wider than the page goes on in more rows.
    public func posted(
        _ chips: [Chip], from eye: Eye, row: Double, keeps: [CGRect] = [], width: (Chip) -> Double
    ) -> [Posted] {
        let room = eye.clear.insetBy(dx: 8, dy: 8)
        return chips.reduce(into: []) { posted, chip in
            let wide = width(chip)
            let size = CGSize(width: min(wide, room.width), height: row * max(1, (wide / max(room.width, 1)).rounded(.up)))
            let taken = keeps + posted.map(\.box)
            let spots = chip.rows(size, in: room)
            let box = spots.first { box in !taken.contains { $0.insetBy(dx: -4, dy: -3.9).intersects(box) } } ?? spots[0]
            posted.append(Posted(chip: chip, box: box))
        }
    }
}

extension Diorama.Chip {
    /// Where it may stand: at its own edge or corner, then a row further in at a time.
    fileprivate func rows(_ size: CGSize, in room: CGRect) -> [CGRect] {
        let x =
            switch way {
            case 1, 2, 3: room.maxX - size.width
            case 5, 6, 7: room.minX
            default: room.midX - size.width / 2
            }
        let first =
            switch way {
            case 7, 0, 1: room.minY
            case 3, 4, 5: room.maxY - size.height
            default: room.midY - size.height / 2
            }
        let steps = (0..<40).flatMap { step in
            switch way {
            case 7, 0, 1: [Double(step)]
            case 3, 4, 5: [-Double(step)]
            default: step == 0 ? [0] : [Double(step), -Double(step)]
            }
        }
        return steps.map { CGRect(origin: CGPoint(x: x, y: first + $0 * 12), size: size) }
            .filter { $0.minY >= room.minY && $0.maxY <= room.maxY }.nonEmpty(CGRect(origin: CGPoint(x: x, y: first), size: size))
    }
}

extension [CGRect] {
    fileprivate func nonEmpty(_ last: CGRect) -> [CGRect] { isEmpty ? [last] : self }
}

extension Eye {
    /// Which eighth of a turn a spot lies in from the middle of the view, clockwise from straight up.
    func way(to spot: GroundSpot) -> Int {
        let at = point(spot)
        let turn = atan2(at.x - clear.midX, clear.midY - at.y) / (.pi / 4)
        return (Int(turn.rounded()) + 8) % 8
    }
}

/// "Goblin 1, 2": in the names' own order, and "Wolf ×3" for those the table tells apart by nothing.
private func crowd(_ names: [String]) -> String {
    let each = Set(names).sorted { $0.compare($1, options: [.numeric, .caseInsensitive]) == .orderedAscending }
    return together(
        each.map { name in
            let count = names.filter { $0 == name }.count
            return count > 1 ? "\(name) ×\(count)" : name
        })
}
