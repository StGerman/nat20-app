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

    /// How far a chip steps, the smallest step first.
    private static let steps: [Double] = (0..<200).flatMap { (step: Int) -> [Double] in [Double(step * 4), Double(step * -4)] }

    /// The chips at the edge, each as near to those it names as the page has room, the nearest first. It steps up
    /// or down from there so as not to lie over another chip or over what the page `keeps`, and where two rows are
    /// enough, not over somebody in the view or a name. One wider than the page goes on in more rows: `size` is
    /// its one row.
    public func posted(
        _ chips: [Chip], from eye: Eye, keeps: [CGRect] = [], names: [Name] = [], size: (Chip) -> CGSize
    ) -> [Posted] {
        let room = eye.clear.insetBy(dx: 8, dy: 8)
        let seen = tokens.filter { whole($0, from: eye) }.map { eye.disc($0.lies) }
        return chips.reduce(into: []) { posted, chip in
            let (row, at) = (size(chip), eye.point(chip.to))
            let high = row.height * max(1, (row.width / max(room.width, 1)).rounded(.up))
            let size = CGSize(width: min(row.width, room.width), height: min(high, room.height))
            let taken = (keeps + posted.map(\.box)).map { $0.insetBy(dx: -4, dy: -4) }
            let first = CGRect(
                x: min(max(at.x - size.width / 2, room.minX), room.maxX - size.width),
                y: min(max(at.y - size.height / 2, room.minY), room.maxY - size.height), width: size.width, height: size.height)
            let free = Self.steps.map { first.offsetBy(dx: 0, dy: $0) }.filter { box in
                room.insetBy(dx: -0.01, dy: -0.01).contains(box) && !taken.contains { $0.intersects(box) }
            }
            let clear = free.first { box in
                !seen.contains { $0.touches(box) } && !names.contains { $0.box.intersects(box) } && abs(box.minY - first.minY) <= 60
            }
            posted.append(Posted(chip: chip, box: clear ?? free.first ?? first))
        }
    }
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
