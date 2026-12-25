import Seat

/// A fight as it opens (design §7.2, decision 42): who stands against the player, by the place they
/// stand at, and who goes first. It stays in the story after the row `after`. No feet and nothing of
/// the foes' health (Rule 3).
public struct FightOpening: Equatable, Sendable, Encodable {
    /// Where foes stand, for the words the views say it in.
    public enum Spot: Hashable, Sendable, Encodable {
        /// By a landmark, as the table names it.
        case by(String)
        /// Within the player's reach.
        case beside
        /// Near nothing that has a name.
        case open
    }

    /// The foes at one place.
    public struct Foes: Equatable, Sendable, Encodable {
        public var handles: [String]
        /// "Goblin 1, 2": the names, one word for those who differ only by number.
        public var names: String
        /// Nil when the table has not said where they stand.
        public var spot: Spot?
    }

    /// The story row it follows; nil when the fight opens the story.
    public var after: Int?
    public var foes: [Foes]
    /// Who goes first, as a name in the middle of a sentence; nil when it is the player.
    public var first: String?
}

/// Closer than this two creatures stand next to each other, and a creature is by a landmark (the
/// table's `NEXT_TO_FT` and `BY_FT`, `go_menu.rs`).
private let (nextTo, near) = (7.5, 15.0)

/// One foe on the ground: how far from the player, and by what.
private struct Standing {
    var handle: String
    var spot: FightOpening.Spot?
    var apart = Double.infinity
}

extension PageView {
    /// The story takes the fight's opening when the engine starts one.
    func fought(_ event: TableEvent) -> PageView {
        guard event.body["event"]?["kind"]?.string == "combat_started" else { return self }
        let order = (event.body["event"]?["participants"]?.array ?? []).compactMap(\.string)
        var page = self
        page.fights.append(
            FightOpening(after: story.last?.id, foes: foes(among: order, event), first: order.first.flatMap { goesFirst($0, event) }))
        return page
    }

    /// The foes grouped by where they stand, the nearest group first.
    private func foes(among order: [String], _ event: TableEvent) -> [FightOpening.Foes] {
        let standing = order.filter(isFoe).map(standing).sorted { ($0.apart, $0.handle) < ($1.apart, $1.handle) }
        var spots: [FightOpening.Spot?] = []
        for foe in standing where !spots.contains(foe.spot) { spots.append(foe.spot) }
        return spots.map { spot in
            let handles = standing.filter { $0.spot == spot }.map(\.handle).sorted()
            return FightOpening.Foes(handles: handles, names: together(handles.map { fighter($0, event) }), spot: spot)
        }
    }

    /// The shown panel, then the one still waiting for its narration: the first knows where they stood
    /// before anybody moved, the second everyone who has come since.
    private var frames: [TableEvent] { [situation, frame].compactMap(\.self) }

    /// Hostile by either panel. One the table has not shown yet came with the fight: a foe too.
    private func isFoe(_ handle: String) -> Bool {
        guard handle != me, hello?.hello.names?[handle] == nil else { return false }
        let sides = frames.compactMap { frame in
            frame.body["situation"]?["creatures"]?.array?.first { $0["handle"]?.string == handle }?["side"]?.string
        }
        return sides.last.map { $0 == "hostile" } ?? true
    }

    private func standing(_ handle: String) -> Standing {
        guard let positions = frames.compactMap({ $0.body["positions"] }).first(where: { $0["creatures"]?[handle] != nil }) else {
            return Standing(handle: handle)
        }
        let at = Feet(positions["creatures"]?[handle])
        let apart = at.apart(Feet(positions["me"]))
        if apart <= nextTo { return Standing(handle: handle, spot: .beside, apart: apart) }
        let marks = (positions["anchors"]?.array ?? []).map { (name: $0["name"]?.string ?? "", far: at.apart(Feet($0["position_ft"]))) }
        let nearest = marks.filter { $0.far <= near && !$0.name.isEmpty }.min { $0.far < $1.far }
        return Standing(handle: handle, spot: nearest.map { .by($0.name) } ?? .open, apart: apart)
    }

    /// A fighter as the fight's own line names them.
    private func fighter(_ handle: String, _ event: TableEvent) -> String {
        event.body["names"]?[handle]?.string ?? shownName(handle)
    }

    /// Nil for the player. "goblin 2" is a word, "Torva" and a foe the party knows by name are names.
    private func goesFirst(_ handle: String, _ event: TableEvent) -> String? {
        guard handle != me else { return nil }
        let name = fighter(handle, event)
        let known = hello?.hello.names?[handle] != nil || people.contains { $0["id"]?.string == handle }
        return known ? name : name.prefix(1).lowercased() + name.dropFirst()
    }
}

/// "Goblin 1", "Goblin 2" and "Boss" as "Goblin 1, 2, Boss".
func together(_ names: [String]) -> String {
    var said: [String] = []
    var stem: Substring?
    for name in names {
        let parts = name.split(separator: " ")
        let number = parts.count > 1 && parts.last.map { $0.allSatisfy(\.isNumber) } == true ? parts.last : nil
        let word = number.map { name.dropLast($0.count + 1) }
        said.append(word != nil && word == stem ? number.map(String.init) ?? name : name)
        stem = word
    }
    return said.joined(separator: ", ")
}
