import Seat

/// A name on the yard: where its baseline starts and how it is anchored, in feet from the top left.
public struct Label: Equatable, Sendable, Encodable {
    public var x: Double
    public var y: Double
    public var anchor: String
    public var text: String?
}

/// One standing on the yard, as the lens draws it.
public struct YardToken: Equatable, Sendable, Encodable {
    public var handle: String
    public var name: String
    /// The engine's name for its kind, for its face.
    public var kind: String?
    public var x: Double
    public var y: Double
    /// Its side, `gone` once the panel no longer lists it, and ` down` when it is down.
    public var cls: String
    public var title: String
    public var label: Label
    /// Swift's own (nat20-table decision 0171): the mark it minds, and the way it took to one.
    public var heed: Heed?
    public var way: WayTo?
    /// Swift's own (CON-163): made larger or smaller, or inside another.
    public var changed: Changed?
}

/// The yard drawn from the engine's positions and the scene's anchors, in feet, north up (`page/screen.ts`).
public struct Yard: Equatable, Sendable, Encodable {
    /// A name's place, by a word the views can say: SwiftUI has a `Label` of its own.
    public typealias Name = Label

    public struct Anchor: Equatable, Sendable, Encodable {
        public var id: String
        public var name: String
        public var x: Double
        public var y: Double
        public var label: Label
    }

    public var width: Double
    public var height: Double
    /// How far the human may still walk this turn, drawn as a ring; 0 for none.
    public var walk: Double
    public var me: YardToken
    public var who: [YardToken]
    public var anchors: [Anchor]
    /// Swift's own (system design §6.3): the place's painted plan and the ground it covers, in the
    /// yard's feet from its top left; it may reach past the yard's edges (MAP-39, nat20-table #590).
    public var underlay: Underlay?
    /// Swift's own (nat20-table decision 0171): what is heard or seen somewhere; nil when nothing is.
    public var marks: [YardMark]?
    /// Swift's own (CON-163): who is away, each a line beside the map; nil when nobody is.
    public var away: [Away]?

    public struct Underlay: Equatable, Sendable, Encodable {
        public var light: String
        public var dark: String?
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
    }
}

/// What «Где все» shows: the yard, or the road.
public enum Lens: Equatable, Sendable, Encodable {
    case road([String])
    case yard(Yard)

    private enum Keys: String, CodingKey { case road, yard }

    public func encode(to encoder: Encoder) throws {
        var out = encoder.container(keyedBy: Keys.self)
        switch self {
        case .road(let map): try out.encode(map, forKey: .road)
        case .yard(let yard): try out.encode(yard, forKey: .yard)
        }
    }
}

/// A point in the engine's feet.
struct Feet {
    let x: Double
    let y: Double

    init(_ at: JSONValue?) {
        x = at?["x_ft"]?.number ?? 0
        y = at?["y_ft"]?.number ?? 0
    }

    func apart(_ other: Feet) -> Double {
        ((x - other.x) * (x - other.x) + (y - other.y) * (y - other.y)).squareRoot()
    }
}

extension PageView {
    /// What «Где все» shows now: the yard in a fight or wherever positions came, else the road.
    public func lens() -> Lens? {
        let positions = situation?.body["positions"]
        let road = panel?["road"]?["map"]?.array?.compactMap(\.string)
        if let positions, panel?["mode"]?.string == "combat" || road == nil { return .yard(yard(positions)) }
        if let road, !road.isEmpty { return .road(road) }
        return nil
    }

    /// The yard: every mark in the yard's feet, and each name where no other name or mark covers it.
    func yard(_ positions: JSONValue) -> Yard {
        let words = Words(language)
        let mine = Feet(positions["me"])
        // Swift keeps no key order: the creatures go in their handles' order, as the goldens replay them.
        let who = (positions["creatures"]?.object ?? [:]).sorted { $0.key < $1.key }.map { ($0.key, Feet($0.value)) }
        let anchors = (positions["anchors"]?.array ?? []).map { ($0, Feet($0["position_ft"])) }
        let (seen, changes) = (SeenMarks(positions), SeenChanges(positions))
        let walk = walkLeft
        let xs = [mine.x - walk, mine.x + walk] + who.map(\.1.x) + anchors.map(\.1.x) + seen.places.map(\.x)
        let ys = [mine.y - walk, mine.y + walk] + who.map(\.1.y) + anchors.map(\.1.y) + seen.places.map(\.y)
        let pad = 8.0
        let (x0, x1) = ((xs.min() ?? 0) - pad, (xs.max() ?? 0) + pad)
        let (y0, y1) = ((ys.min() ?? 0) - pad, (ys.max() ?? 0) + pad)
        // North is up: the engine's y grows away from the viewer, the screen's grows down.
        let frame = YardFrame(x0: x0, y1: y1)
        let names = who.map { shownName($0.0) }
        let placed = labels(frame, mine: mine, who: zip(who, names).map { ($0.0, $0.1, changes.label($0.0, $1)) }, anchors: anchors, seen)
        func label(_ key: String, _ text: String? = nil) -> Label {
            let at = placed[key]
            return Label(x: at?.x ?? 0, y: at?.y ?? 0, anchor: at?.anchor ?? "middle", text: text)
        }
        var you = YardToken(
            handle: me, name: named(me), x: frame.x(mine), y: frame.y(mine), cls: "me", title: named(me),
            label: label("who:\(me)", changes.label(me, words.text("ui.page.you"))))
        you.changed = changes.changed[me]
        you.mind(seen, at: mine, frame)
        let tokens = zip(who, names).map { pair, name in
            var token = token(pair.0, name, (frame.x(pair.1), frame.y(pair.1)), label("who:\(pair.0)", changes.label(pair.0, name)), words)
            token.changed = changes.changed[pair.0]
            token.mind(seen, at: pair.1, frame)
            return token
        }
        return Yard(
            width: x1 - x0, height: y1 - y0, walk: walk, me: you, who: tokens,
            anchors: anchors.map { anchor, at in
                let id = anchor["id"]?.string ?? ""
                return .init(id: id, name: anchor["name"]?.string ?? "", x: frame.x(at), y: frame.y(at), label: label("place:\(id)"))
            }, underlay: underlay(frame),
            marks: seen.all.isEmpty
                ? nil
                : seen.all.map {
                    let sign = label("mark:\($0.handle)", $0.name)
                    return .init(handle: $0.handle, name: $0.name, heard: $0.heard, x: frame.x($0.at), y: frame.y($0.at), label: sign)
                }, away: changes.away.isEmpty ? nil : changes.away)
    }

    /// Each name placed where no other name or mark covers it, by its key.
    private func labels(
        _ frame: YardFrame, mine: Feet, who: [(String, Feet, String)], anchors: [(JSONValue, Feet)], _ seen: SeenMarks
    ) -> [String: Placed] {
        var asks = [
            LabelAsk(
                key: "who:\(me)", text: Words(language).text("ui.page.you"), size: 1.3, x: frame.x(mine), y: frame.y(mine), spots: meSpots)
        ]
        asks += who.map { LabelAsk(key: "who:\($0.0)", text: $0.2, size: 1.3, x: frame.x($0.1), y: frame.y($0.1), spots: tokenSpots) }
        asks += seen.all.map {
            LabelAsk(key: "mark:\($0.handle)", text: $0.name, size: 1.3, x: frame.x($0.at), y: frame.y($0.at), spots: tokenSpots)
        }
        asks += anchors.map { anchor, at in
            LabelAsk(
                key: "place:\(anchor["id"]?.string ?? "")", text: anchor["name"]?.string ?? "", size: 1.3, x: frame.x(at), y: frame.y(at),
                spots: placeSpots)
        }
        var taken = [(mine, 1.9)] + who.map { ($0.1, 1.9) }
        taken += anchors.map { ($0.1, 0.75) }
        taken += seen.all.map { ($0.at, 1.8) }
        var marks = taken.map { Mark(x: frame.x($0.0), y: frame.y($0.0), radius: $0.1) }
        // The arrow on the rim of whoever minds a mark: the name takes a side it leaves free.
        for (handle, at) in [(me, mine)] + who.map({ ($0.0, $0.1) }) {
            guard let heed = seen.heed(handle, at: at) else { continue }
            marks.append(Mark(x: frame.x(at) + heed.dx * 2.5, y: frame.y(at) + heed.dy * 2.5, radius: 0.8))
        }
        return Dictionary(placeLabels(asks, marks).map { ($0.key, $0) }, uniquingKeysWith: { _, last in last })
    }

    /// One the panel no longer lists has left the fight: drawn faded where it was last.
    private func token(_ handle: String, _ name: String, _ at: (x: Double, y: Double), _ label: Label, _ words: Words) -> YardToken {
        let creature = (panel?["creatures"]?.array ?? []).first { $0["handle"]?.string == handle }
        let health = creature?["health"]?.string
        let band = health.map { words.text("ui.panel.health.\($0)") }
        let down = creature == nil || health == "down" ? " down" : ""
        let title = [name, band ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
        return YardToken(
            handle: handle, name: name, kind: creature?["kind"]?.string, x: at.x, y: at.y,
            cls: "\(creature?["side"]?.string ?? "gone")\(down)", title: title, label: label)
    }

    /// The plan under the yard, when the place has one and the ground it covers.
    private func underlay(_ frame: YardFrame) -> Yard.Underlay? {
        let place = situation?.body["place"]
        guard let light = place?["plan_art"]?["light"]?.string, let ground = place?["plan_frame_ft"],
            let west = ground["west_ft"]?.number, let east = ground["east_ft"]?.number,
            let south = ground["south_ft"]?.number, let north = ground["north_ft"]?.number, east > west, north > south
        else { return nil }
        return Yard.Underlay(
            light: light, dark: place?["plan_art"]?["dark"]?.string, x: west - frame.x0, y: frame.y1 - north, width: east - west,
            height: north - south)
    }

    /// How far the human may still walk this turn.
    private var walkLeft: Double {
        guard case .moves(_, let prompt, let options) = dock, prompt == .combatTurn else { return 0 }
        return options?.body["budget"]?["movement_ft"]?.number ?? 0
    }
}

extension YardToken {
    /// Takes in the mark it minds and the way it took to one; one who is down or gone looks nowhere.
    fileprivate mutating func mind(_ seen: SeenMarks, at place: Feet, _ frame: YardFrame) {
        heed = cls.contains("gone") || cls.contains("down") ? nil : seen.heed(handle, at: place)
        way = seen.way(handle).map { WayTo(mark: $0.mark, x: frame.x($0.from), y: frame.y($0.from)) }
    }
}

/// The yard's frame: x from its left edge, y down from its top.
private struct YardFrame {
    let x0: Double
    let y1: Double

    func x(_ at: Feet) -> Double { at.x - x0 }
    func y(_ at: Feet) -> Double { y1 - at.y }
}
