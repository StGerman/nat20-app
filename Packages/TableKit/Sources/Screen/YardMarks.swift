import Seat

/// What is heard or seen at a place of the yard (nat20-table protocol §10, `marks`), as the Narrator
/// named it: the table never says what is behind it.
public struct YardMark: Equatable, Sendable, Encodable {
    public var handle: String
    public var name: String
    /// Heard there, else seen.
    public var heard: Bool
    public var x: Double
    public var y: Double
    public var label: Label
}

/// Which way a token that minds a mark looks: the mark's name, and one step toward it on the screen.
public struct Heed: Equatable, Sendable, Encodable {
    public var mark: String
    public var dx: Double
    public var dy: Double
}

/// The way a token took to the mark it stands at: where it set out from, in the yard's feet.
public struct WayTo: Equatable, Sendable, Encodable {
    public var mark: String
    public var x: Double
    public var y: Double
}

/// The marks as the seat sent them, in the engine's feet.
struct SeenMarks {
    struct One {
        let handle: String
        let name: String
        let heard: Bool
        let at: Feet
        let noticed: [String]
        let came: [String: Feet]
    }

    let all: [One]

    init(_ positions: JSONValue) {
        all = (positions["marks"]?.array ?? []).map { mark in
            One(
                handle: mark["handle"]?.string ?? "", name: mark["name"]?.string ?? "", heard: mark["kind"]?.string != "image",
                at: Feet(mark["position_ft"]), noticed: (mark["noticed"]?.array ?? []).compactMap(\.string),
                came: (mark["came"]?.object ?? [:]).mapValues { Feet($0) })
        }
    }

    /// Every place the yard must hold for them.
    var places: [Feet] { all.flatMap { [$0.at] + $0.came.values } }

    /// Which way the one at `at` looks, on a screen whose y grows down; none when it minds no mark or
    /// stands on it.
    func heed(_ handle: String, at: Feet) -> Heed? {
        guard let mark = all.first(where: { $0.noticed.contains(handle) }) else { return nil }
        let far = mark.at.apart(at)
        guard far > 0.5 else { return nil }
        return Heed(mark: mark.name, dx: (mark.at.x - at.x) / far, dy: (at.y - mark.at.y) / far)
    }

    /// The mark it walked to and stands at, with where it set out from.
    func way(_ handle: String) -> (mark: String, from: Feet)? {
        all.lazy.compactMap { mark in mark.came[handle].map { (mark.name, $0) } }.first
    }
}
