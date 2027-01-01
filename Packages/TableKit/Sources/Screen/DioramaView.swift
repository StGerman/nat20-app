import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// What the page shows of a diorama from one eye (docs/who-is-where-design.md §3): what it opens on, who is
/// named at the edge, and where the names and the ring's words go. Points of the page throughout.
extension Diorama {
    /// The view the page opens on: the player and everyone standing within 25 feet, none of them cut by an
    /// edge, and otherwise as close as it can be. The nearest come first when not all of them fit.
    public func opening(_ page: CGSize, top: Double = 0, dock: Double = 0, side: Double = 1) -> Eye {
        var eye = Eye(target: you?.lies ?? frame.middle, page: page, top: top, dock: dock)
        eye.side = side
        var company = near
        while true {
            if let found = closest(eye, on: company.map(\.lies)) { return found }
            guard company.count > 1 else { return eye }
            company.removeLast()
        }
    }

    /// Whether everyone the page would open on is whole in this view, so that it need not move after them.
    public func holds(_ eye: Eye) -> Bool { near.allSatisfy { whole($0, from: eye) } }

    /// The player and everyone standing within 25 feet, the nearest first.
    private var near: [Token] {
        tokens.filter { $0.side == .you || ($0.standing && Double($0.feet) <= Self.company) }.sorted { $0.feet < $1.feet }
    }

    /// The closest eye that has all these spots whole between the bars; nil when none does.
    private func closest(_ eye: Eye, on spots: [GroundSpot]) -> Eye? {
        // Never closer than a token's usual size, so that the place and the ring are seen around the faces.
        var (near, far) = (1.0, eye.farthest(frame))
        func look(_ zoom: Double) -> Eye? {
            var eye = eye
            eye.zoom = zoom
            for _ in 0..<4 { eye.centre(on: spots) }
            eye.keep(inside: frame)
            return spots.allSatisfy { eye.disc($0).inside(eye.clear) } ? eye : nil
        }
        if let found = look(near) { return found }
        guard var best = look(far) else { return nil }
        for _ in 0..<12 {
            let zoom = (near + far) / 2
            if let found = look(zoom) { (best, far) = (found, zoom) } else { near = zoom }
        }
        return best
    }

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

    /// Whether a token is whole between the bars.
    func whole(_ token: Token, from eye: Eye) -> Bool { eye.disc(token.lies).inside(eye.clear) }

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
}

extension Diorama {
    /// A name to write: whose, its words with whatever stands before them, and how wide they are.
    public struct Lettering: Sendable {
        public var size: Double
        /// The width of a token's words, and of a sign's.
        public var width: @Sendable (_ words: String) -> Double
        /// A token's words: "you", "wolf 2, down", a foe's with its mark.
        public var words: @Sendable (Token) -> String

        public init(size: Double, words: @escaping @Sendable (Token) -> String, width: @escaping @Sendable (String) -> Double) {
            (self.size, self.words, self.width) = (size, words, width)
        }
    }

    public struct Name: Equatable, Sendable {
        /// The token's handle, or the sign's id.
        public var id: String
        public var words: String
        public var box: CGRect
    }

    /// The names, each beside its own token: never over another's token or another name (rule W5). The
    /// player's goes first, then those who stand, the nearest first, those who are down, and the places.
    /// Where somebody standing would be left without one, they choose their spot before the others.
    /// One with no free spot at all is left out: a tap on the token says it.
    public func names(from eye: Eye, _ lettering: Lettering) -> [Name] {
        let seen = tokens.filter { !$0.gone }.sorted { ($0.down ? 1 : 0, $0.feet, $0.handle) < ($1.down ? 1 : 0, $1.feet, $1.handle) }
        let people = seen.map { NameAsk(id: $0.handle, words: lettering.words($0), disc: eye.disc($0.lies), first: $0.standing) }
        let places = signs.map { sign in
            let at = eye.point(sign.at)
            return NameAsk(id: sign.id, words: sign.name, disc: Oval(x: at.x, y: at.y, width: 5, height: 5), first: false)
        }
        var asks = (people + places).filter { $0.disc.inside(eye.clear) }
        var best: (names: [Name], missing: Int) = ([], .max)
        for _ in 0..<6 {
            let names = write(asks, from: eye, lettering)
            let missing = asks.filter { ask in ask.first && !names.contains { $0.id == ask.id } }
            if missing.count < best.missing { best = (names, missing.count) }
            if missing.isEmpty { break }
            asks = missing + asks.filter { ask in !missing.contains { $0.id == ask.id } }
        }
        return best.names
    }

    /// Each name in turn at its first free spot.
    private func write(_ asks: [NameAsk], from eye: Eye, _ lettering: Lettering) -> [Name] {
        let discs = tokens.map { (id: $0.handle, disc: eye.disc($0.lies)) }
        return asks.reduce(into: []) { names, ask in
            let size = CGSize(width: lettering.width(ask.words), height: lettering.size * 1.25)
            let free = ask.spots(size).first { box in
                eye.clear.contains(box) && !names.contains { $0.box.intersects(box) }
                    && !discs.contains { $0.id != ask.id && $0.disc.touches(box) }
            }
            if let free { names.append(Name(id: ask.id, words: ask.words, box: free)) }
        }
    }

    /// Where the ring's words go: on a stretch of it between the bars, clear of every token and name, the
    /// stretch nearest the player's feet first. Nil with no ring, or when none of it is free.
    public func ringWords(from eye: Eye, size: CGSize, names: [Name]) -> CGPoint? {
        guard walk > 0, let you else { return nil }
        let discs = tokens.map { eye.disc($0.lies) }
        for turn in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8, -8, 9, -9, 10, -10, 11, -11, 12] {
            let angle = Double(turn) * .pi / 12
            let at = eye.point(GroundSpot(east: you.lies.east + sin(angle) * walk, north: you.lies.north - cos(angle) * walk))
            let box = CGRect(x: at.x - size.width / 2, y: at.y - size.height / 2, width: size.width, height: size.height)
            if eye.clear.contains(box), !discs.contains(where: { $0.touches(box) }), !names.contains(where: { $0.box.intersects(box) }) {
                return at
            }
        }
        return nil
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

private struct NameAsk {
    let id: String
    let words: String
    let disc: Oval
    /// Somebody standing, whose name must be there.
    let first: Bool

    /// Around the disc: below it first, then above, to the right and to the left, slid along it where that
    /// is taken, and the same again further out.
    func spots(_ size: CGSize) -> [CGRect] {
        let gap = 2.0
        return [0, 0.6, 1.2].flatMap { out in
            let wide = disc.width + size.width / 2 + gap + out * size.height
            let deep = disc.height + size.height / 2 + gap + out * size.height
            let across = [0.35, -0.35, 0.7, -0.7, 1, -1].map { $0 * wide }
            let sides = [0, 0.5, -0.5].map { $0 * deep }.flatMap { [(wide, $0), (-wide, $0)] }
            return ([(0, deep), (0, -deep)] + sides + across.flatMap { [($0, deep), ($0, -deep)] }).map {
                CGRect(x: disc.x + $0.0 - size.width / 2, y: disc.y + $0.1 - size.height / 2, width: size.width, height: size.height)
            }
        }
    }
}

extension GroundFrame {
    var middle: GroundSpot { GroundSpot(east: (west + east) / 2, north: (south + north) / 2) }
}

extension Eye {
    /// Moves so that what these spots take up lies in the middle between the bars.
    fileprivate mutating func centre(on spots: [GroundSpot]) {
        let discs = spots.map(disc)
        guard let west = discs.map({ $0.x - $0.width }).min(), let east = discs.map({ $0.x + $0.width }).max(),
            let north = discs.map({ $0.y - $0.height }).min(), let south = discs.map({ $0.y + $0.height }).max(),
            let to = spot(CGPoint(x: (west + east) / 2, y: (north + south) / 2))
        else { return }
        target = to
    }

    /// Which eighth of a turn a spot lies in from the middle of the view, clockwise from straight up.
    func way(to spot: GroundSpot) -> Int {
        let at = point(spot)
        let turn = atan2(at.x - clear.midX, clear.midY - at.y) / (.pi / 4)
        return (Int(turn.rounded()) + 8) % 8
    }
}
