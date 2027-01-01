import Foundation
import Seat

/// What lies past the place's edge (docs/who-is-where-design.md §3, "Around the place"): the same land
/// running on, with its roads and waters, trees in rows and mist between them, so that no far edge is
/// seen. Nobody walks there. A room has nothing around it but the dark.
struct Land {
    let model: Wire.SeatModel
    let solids: Solids
    /// The same place has the same trees every time it opens.
    private var chance = Chance(seed: 11)

    init(model: Wire.SeatModel, solids: Solids) { (self.model, self.solids) = (model, solids) }

    private var frame: Wire.SeatPlanFrame { model.frameFt }
    /// How far the land goes: past the last mist.
    private static let reach = 300.0

    mutating func build(into mesh: inout Mesh) {
        ground(into: &mesh)
        guard model.around.land != .indoors else { return }
        meadow(into: &mesh)
        for run in model.around.runs { self.run(run, into: &mesh) }
        for line in linesToTheEdge { solids.add(line, nil, to: &mesh) }
        trees(into: &mesh)
        grass(into: &mesh)
    }

    // MARK: Flat

    private func ground(into mesh: inout Mesh) {
        let brush = Mesh.Brush(picture: .art(model.ground), shade: .ground, flat: true)
        mesh.flat((frame.westFt, frame.eastFt), (frame.southFt, frame.northFt), 0, ((0, 1), (0, 1)), brush)
    }

    private func meadow(into mesh: inout Mesh) {
        let far = Self.reach, feet = 46.0
        let brush = Mesh.Brush(picture: .own(.meadow), casts: false, shade: .none, loose: true, flat: true)
        let (east, north) = ((-far, far), (-far * 0.65, far * 1.1))
        mesh.flat(east, north, -0.04, ((east.0 / feet, east.1 / feet), (north.0 / feet, north.1 / feet)), brush)
    }

    /// A road or a water going on from where it crosses the edge; its picture is twice as long as wide.
    private func run(_ run: Wire.SeatRun, into mesh: inout Mesh) {
        let brush = Mesh.Brush(
            picture: .own(run.kind == .water ? .creek : .road), mode: .strip, casts: false, shade: .none, flat: true)
        let wide = max(run.toFt - run.fromFt, 1)
        // The picture's soft sides lie outside the road, so that they meet the grass.
        let (low, high) = (run.fromFt - wide * 0.08, run.toFt + wide * 0.08)
        let long = Self.reach / 2
        let copies = long / (wide * 2)
        switch run.edge {
        case .north: mesh.flat((low, high), (frame.northFt, frame.northFt + long), -0.02, ((0, 1), (0, copies)), brush)
        case .south: mesh.flat((low, high), (frame.southFt - long, frame.southFt), -0.02, ((0, 1), (0, copies)), brush)
        case .east: mesh.flat((frame.eastFt, frame.eastFt + long), (low, high), -0.02, ((0, copies), (0, 1)), brush)
        case .west: mesh.flat((frame.westFt - long, frame.westFt), (low, high), -0.02, ((0, copies), (0, 1)), brush)
        case .unknown: break
        }
    }

    // MARK: Standing

    /// A hedge or a fence that ends on the edge of the place runs on past it.
    private var linesToTheEdge: [Wire.SeatSolid.LineBody] {
        model.solids.flatMap { solid -> [Wire.SeatSolid.LineBody] in
            guard case .line(let line) = solid, line.pointsFt.count > 1 else { return [] }
            let points = line.pointsFt
            return [(points[0], points[1]), (points[points.count - 1], points[points.count - 2])].compactMap { end, before in
                guard end.count == 2, before.count == 2, onTheEdge(end) else { return nil }
                let (east, north) = (end[0] - before[0], end[1] - before[1])
                let long = max(hypot(east, north), 0.001)
                let on = [end[0] + east / long * 130, end[1] + north / long * 130]
                // From left to right, so that the picture goes on in the same way.
                return .init(
                    heightFt: line.heightFt, pointsFt: on[0] < end[0] ? [on, end] : [end, on], skin: line.skin, thickFt: line.thickFt)
            }
        }
    }

    private func onTheEdge(_ at: [Double]) -> Bool {
        min(abs(at[0] - frame.westFt), abs(at[0] - frame.eastFt), abs(at[1] - frame.southFt), abs(at[1] - frame.northFt)) < 0.6
    }

    /// Whether a road or a water runs there.
    private func runs(_ east: Double, _ north: Double, _ room: Double) -> Bool {
        model.around.runs.contains { run in
            let (along, past) =
                switch run.edge {
                case .north: (east, north - frame.northFt)
                case .south: (east, frame.southFt - north)
                case .east: (north, east - frame.eastFt)
                case .west: (north, frame.westFt - east)
                case .unknown: (0, -1)
                }
            return past > -room && along > run.fromFt - room && along < run.toFt + room
        }
    }

    /// Where on the picture each of its five trees stands, in points across.
    private static let five: [Mesh.Range] = [(12, 335), (343, 624), (632, 900), (908, 1213), (1221, 1522)]

    /// Rows of trees behind the place, wider the farther they are, and a few at its sides. None
    /// stands to the south, between the eye and the people.
    private mutating func trees(into mesh: inout Mesh) {
        let wood = model.around.land == .wood
        guard wood || model.around.land == .meadow else { return }
        let middle = (frame.westFt + frame.eastFt) / 2
        // How far behind the place each row stands; the farther, the wider.
        for past in [13.0, 28, 48, 70, 98, 130] {
            let (count, wide) = (wood ? 18 : 9, 105 + past)
            for index in 0..<count {
                let east = middle + wide * ((Double(index) + 0.15 + chance.next() * 0.7) / Double(count) - 0.5)
                tree(east, frame.northFt + past + chance.next() * 9, 23 + chance.next() * 7, into: &mesh)
            }
        }
        for side in [-1.0, 1] {
            let edge = side < 0 ? frame.westFt : frame.eastFt
            var north = frame.southFt + 2
            while north < frame.northFt + 8 {
                tree(edge + side * (13 + chance.next() * 12), north + chance.next() * 8, 23 + chance.next() * 4, into: &mesh)
                north += wood ? 12 : 24
            }
        }
    }

    private mutating func tree(_ east: Double, _ north: Double, _ tall: Double, into mesh: inout Mesh) {
        let (left, right) = Self.five[min(Int(chance.next() * 5), 4)]
        let wide = tall * (right - left) / 919
        guard !runs(east, north, wide * 0.3) else { return }
        let brush = Mesh.Brush(picture: .own(.trees), mode: .cut, shade: .none, sway: 0.3)
        mesh.upright((east - wide / 2, east + wide / 2, north), tall, ((left / 1534, right / 1534), (0.02, 1)), brush)
    }

    private mutating func grass(into mesh: inout Mesh) {
        guard model.around.land != .water else { return }
        let brush = Mesh.Brush(picture: .own(.grass), mode: .grass, casts: false, sway: 0.34)
        let (west, south) = (frame.westFt - 55, frame.southFt - 25)
        var tufts: [Tuft] = []
        for _ in 0..<420 {
            let (east, north) = (west + chance.next() * (frame.eastFt + 55 - west), south + chance.next() * (frame.northFt + 60 - south))
            let tuft = Tuft(east: east, north: north, tall: 2 + chance.next() * 1.6, kind: min(Int(chance.next() * 4), 3))
            let inside = east > frame.westFt - 1 && east < frame.eastFt + 1 && north > frame.southFt - 1 && north < frame.northFt + 1
            if !inside, !runs(east, north, 1) { tufts.append(tuft) }
        }
        // The farthest first: a tuft's soft edges lie over what is behind it.
        for tuft in tufts.sorted(by: { $0.north > $1.north }) {
            let part = Double(tuft.kind) / 4
            let foot = (tuft.east - tuft.tall / 2, tuft.east + tuft.tall / 2, tuft.north)
            mesh.upright(foot, tuft.tall * 0.92, ((part, part + 0.25), (0, 1)), brush, lean: tuft.tall * 0.28)
        }
    }

    /// A tuft of grass; the picture has four kinds.
    private struct Tuft {
        let east: Double
        let north: Double
        let tall: Double
        let kind: Int
    }

    /// How far behind the place each sheet of mist hangs, and how high it reaches.
    static let mist: [(past: Double, tall: Double)] = [(4.5, 7), (23.5, 10), (35.5, 11), (54.5, 13), (79.5, 15), (107.5, 17)]

    /// The sheets of mist, the farthest first. They come after everything else.
    static func mist(behind frame: Wire.SeatPlanFrame, into mesh: inout Mesh) {
        let brush = Mesh.Brush(picture: .own(.meadow), mode: .mist, casts: false, shade: .none)
        for sheet in mist.reversed() {
            let north = frame.northFt + sheet.past
            mesh.upright((-210, 210, north), sheet.tall, ((0, 1), (0, 1)), brush)
        }
    }
}

extension Mesh {
    typealias Range = (Double, Double)

    /// A piece of flat ground; `turned` lays its picture along the east instead of the north.
    mutating func flat(_ east: Range, _ north: Range, _ up: Double, _ over: (Range, Range), _ brush: Brush) {
        func at(_ along: Double, _ past: Double) -> (Double, Double) { brush.turned ? (past, along) : (along, past) }
        face(
            [
                (Point(east.0, north.0, up), at(over.0.0, over.1.0)), (Point(east.1, north.0, up), at(over.0.1, over.1.0)),
                (Point(east.1, north.1, up), at(over.0.1, over.1.1)), (Point(east.0, north.1, up), at(over.0.0, over.1.1)),
            ], brush)
    }

    /// A cut-out that stands on the ground across the view, its top leaning to the south by `lean` feet.
    mutating func upright(
        _ foot: (left: Double, right: Double, north: Double), _ tall: Double, _ over: (Range, Range), _ brush: Brush, lean: Double = 0
    ) {
        face(
            [
                (Point(foot.left, foot.north), (over.0.0, over.1.0)), (Point(foot.right, foot.north), (over.0.1, over.1.0)),
                (Point(foot.right, foot.north - lean, tall), (over.0.1, over.1.1)),
                (Point(foot.left, foot.north - lean, tall), (over.0.0, over.1.1)),
            ], brush, facing: lean > 0 ? Point(0, -0.44, 0.9) : nil)
    }
}

/// Numbers from 0 to 1 that only look like chance: the same seed gives the same ones.
struct Chance {
    private var state: UInt32

    init(seed: UInt32) { state = seed }

    mutating func next() -> Double {
        state &+= 0x6D2B_79F5
        var mixed = (state ^ (state >> 15)) &* (state | 1)
        mixed ^= mixed &+ ((mixed ^ (mixed >> 7)) &* (mixed | 61))
        return Double(mixed ^ (mixed >> 14)) / 4_294_967_296
    }
}
