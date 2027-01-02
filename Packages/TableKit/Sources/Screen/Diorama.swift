import Foundation
import Seat

/// The place as a small model with a token for everyone in it ("Who's where", docs/who-is-where-design.md).
/// It is made from the yard this seat already sees and holds nothing more of anybody (rule W9).
public struct Diorama: Equatable, Sendable, Encodable {
    public enum Side: String, Sendable, Encodable { case you, friend, foe, other }

    public struct Token: Equatable, Sendable, Encodable {
        public var handle: String
        public var name: String
        /// The engine's name for its kind, for its face.
        public var kind: String?
        public var side: Side
        public var down: Bool
        /// The panel no longer lists it: it stays where it was last, faded.
        public var gone: Bool
        /// Where the engine has it, and where its disc lies: within a foot of that (rule W1).
        public var stands: GroundSpot
        public var lies: GroundSpot
        /// How far it is from the player, in whole feet.
        public var feet: Int
        /// The mark it minds: one step toward it, east and north.
        public var heed: GroundSpot?
        /// The way it took to a mark: where it set out from.
        public var way: GroundSpot?
        /// Made larger or smaller, or inside another.
        public var changed: Changed?

        public var standing: Bool { !down && !gone }
    }

    /// A place by its name, or what is heard or seen there.
    public struct Sign: Equatable, Sendable, Encodable {
        public var id: String
        public var name: String
        public var at: GroundSpot
        public var kind: Kind = .place

        public enum Kind: String, Sendable, Encodable { case place, heard, seen }
    }

    /// Everyone, the farthest first: each disc lies over those before it.
    public var tokens: [Token]
    public var signs: [Sign]
    /// How far the player may still walk this turn, in feet; 0 for none.
    public var walk: Double
    public var frame: GroundFrame
    public var hour: Wire.SeatHour
    /// What stands there; nil while the place has no model, and its painted plan is drawn instead.
    public var model: Wire.SeatModel?

    /// Half a token's width in feet, and the least two tokens' middles keep between them where they can.
    static let reach = 1.9
    static let room = 4.0
    /// Who stands nearer than this to the player is always in the opening view.
    static let company = 25.0

    public var you: Token? { tokens.first { $0.side == .you } }
}

extension PageView {
    /// The yard of `lens()` as a diorama; nil on the road.
    public func diorama() -> Diorama? {
        guard let positions = situation?.body["positions"], case .yard(let yard) = lens() else { return nil }
        // The yard counts from its own top left, and the player stands in both.
        let mine = Feet(positions["me"])
        func spot(_ x: Double, _ y: Double) -> GroundSpot {
            GroundSpot(east: mine.x - yard.me.x + x, north: mine.y + yard.me.y - y)
        }
        let all = [yard.me] + yard.who
        let stands = all.map { spot($0.x, $0.y) }
        let tokens = zip(all, zip(stands, lying(all, stands))).map { one, at in
            let was = one.cls.contains("gone") ? met[one.handle] : nil
            return Diorama.Token(
                handle: one.handle, name: was?.name ?? one.name, kind: one.kind ?? was?.kind, side: Diorama.Side(one.cls),
                down: one.cls.contains("down"), gone: one.cls.contains("gone"), stands: at.0, lies: at.1,
                feet: Int(at.0.apart(stands[0]).rounded()), heed: one.heed.map { GroundSpot(east: $0.dx, north: -$0.dy) },
                way: one.way.map { spot($0.x, $0.y) }, changed: one.changed)
        }
        let marks = (yard.marks ?? []).map {
            Diorama.Sign(id: $0.handle, name: $0.name, at: spot($0.x, $0.y), kind: $0.heard ? .heard : .seen)
        }
        let place = situation?.body["place"]
        let model = place?["model"].flatMap(Wire.SeatModel.init)
        return Diorama(
            tokens: tokens.enumerated().sorted { one, other in
                let (near, far) = (other.element, one.element)
                return (near.lies.north, near.under, other.offset) < (far.lies.north, far.under, one.offset)
            }.map(\.element),
            signs: marks + yard.anchors.map { .init(id: $0.id, name: $0.name, at: spot($0.x, $0.y)) }, walk: yard.walk,
            frame: GroundFrame(model?.frameFt) ?? GroundFrame(yard, spot), hour: place?["hour"]?.string.map(Wire.SeatHour.init) ?? .day,
            model: model)
    }
}

/// Where everyone's disc lies: apart from each other, and whoever is inside another in the middle of theirs,
/// two or more of them side by side.
private func lying(_ all: [YardToken], _ stands: [GroundSpot]) -> [GroundSpot] {
    let free = all.indices.filter { all[$0].host(among: all) == nil }
    var lies = stands
    for (at, lie) in zip(free, stepApart(free.map { stands[$0] })) { lies[at] = lie }
    for (host, inside) in Dictionary(grouping: all.indices, by: { all[$0].host(among: all) }) {
        guard let host else { continue }
        for (at, one) in inside.enumerated() {
            let aside = Double(2 * at - inside.count + 1)
            lies[one] = GroundSpot(east: lies[host].east + aside, north: lies[host].north)
        }
    }
    return lies
}

extension Diorama.Token {
    /// Of two at one spot, whoever is inside the other lies over them.
    fileprivate var under: Int { changed?.inside == nil ? 1 : 0 }
}

extension YardToken {
    /// Whoever it is inside of, when they are on the map.
    fileprivate func host(among all: [YardToken]) -> Int? {
        changed?.inside.flatMap { host in all.firstIndex { $0.handle == host && $0.handle != handle } }
    }
}

/// Two who stand closer than a token's width step apart, a foot at most, along the line between them,
/// so that nobody changes places with a neighbour.
func stepApart(_ stands: [GroundSpot]) -> [GroundSpot] {
    var lies = stands
    for _ in 0..<12 {
        for (one, other) in stands.indices.flatMap({ one in stands.indices.dropFirst(one + 1).map { (one, $0) } }) {
            let far = lies[one].apart(lies[other])
            guard far < Diorama.room else { continue }
            let (east, north) = (lies[other].east - lies[one].east, lies[other].north - lies[one].north)
            // On the very same spot, side by side.
            let way = far < 0.01 ? (1, 0) : (east / far, north / far)
            let step = (Diorama.room - far) / 2
            lies[one] = lies[one].moved(way, -step, from: stands[one])
            lies[other] = lies[other].moved(way, step, from: stands[other])
        }
    }
    return lies
}

extension GroundSpot {
    /// Moved along a way, and no farther than a foot from where it began.
    fileprivate func moved(_ way: (Double, Double), _ step: Double, from home: GroundSpot) -> GroundSpot {
        let to = GroundSpot(east: east + way.0 * step, north: north + way.1 * step)
        let far = to.apart(home)
        guard far > 1 else { return to }
        return GroundSpot(east: home.east + (to.east - home.east) / far, north: home.north + (to.north - home.north) / far)
    }
}

extension Diorama.Side {
    /// From the yard's word for it: the seat's own side, as the panel has it.
    fileprivate init(_ cls: String) {
        switch cls.split(separator: " ").first {
        case "me": self = .you
        case "party", "ally", "friendly": self = .friend
        case "hostile": self = .foe
        default: self = .other
        }
    }
}

extension GroundFrame {
    fileprivate init?(_ frame: Wire.SeatPlanFrame?) {
        guard let frame else { return nil }
        self.init(west: frame.westFt, east: frame.eastFt, south: frame.southFt, north: frame.northFt)
    }

    /// The painted plan's, or else the yard's own.
    fileprivate init(_ yard: Yard, _ spot: (Double, Double) -> GroundSpot) {
        let plan = yard.underlay
        let (from, to) = (
            spot(plan?.x ?? 0, plan?.y ?? 0),
            spot((plan?.x ?? 0) + (plan?.width ?? yard.width), (plan?.y ?? 0) + (plan?.height ?? yard.height))
        )
        self.init(west: from.east, east: to.east, south: to.north, north: from.north)
    }
}

extension Wire.SeatModel {
    /// As the table sent it; nil for one that does not read.
    fileprivate init?(_ sent: JSONValue) {
        guard let data = try? JSONEncoder().encode(sent), let read = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
        self = read
    }
}
