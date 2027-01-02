import Foundation
import Seat

/// What lies past the place's edge (docs/who-is-where-design.md §3, "Around the place"): the same land
/// running on, with its roads and waters, trees in rows and mist between them, so that no far edge is
/// seen. Nobody walks there. A room has nothing around it but the dark, and a ship's hold the sea.
struct Land {
    let model: Wire.SeatModel
    let solids: Solids
    /// The same place has the same trees every time it opens.
    private var chance = Chance(seed: 11)

    init(model: Wire.SeatModel, solids: Solids) { (self.model, self.solids) = (model, solids) }

    private var frame: Wire.SeatPlanFrame { model.frameFt }
    /// How far the land goes: past the last mist.
    private static let reach = 300.0
    /// How wide open water's shore is drawn, in feet: the creek's picture, a fifth of it its bank.
    private static let bank = 10.0

    mutating func build(into mesh: inout Mesh) {
        // A room's sheet is clear past its walls, and the dark behind shows through.
        guard !model.around.closed else { return ground(into: &mesh, .strip) }
        if model.around.land != .indoors { meadow(into: &mesh) }
        for run in model.around.runs { self.run(run, into: &mesh) }
        // Last of the flat ones: at its edge it melts into the land under it, and so no seam is seen.
        ground(into: &mesh, .strip)
        for line in linesToTheEdge { solids.add(line, nil, to: &mesh) }
        trees(into: &mesh)
        grass(into: &mesh)
    }

    // MARK: Flat

    /// How much of the place's edge melts away, in feet; the same as in Scenery.metal.
    private static let melts = 4.0

    private func ground(into mesh: inout Mesh, _ mode: Piece.Mode) {
        let brush = Mesh.Brush(picture: .art(model.ground), mode: mode, casts: false, shade: .ground, flat: true)
        mesh.flat((frame.westFt, frame.eastFt), (frame.southFt, frame.northFt), 0, ((0, 1), (0, 1)), brush)
    }

    private func meadow(into mesh: inout Mesh) {
        let far = Self.reach, feet = 46.0
        let brush = Mesh.Brush(picture: .own(.meadow), casts: false, shade: .none, loose: true, flat: true)
        let (east, north) = ((-far, far), (-far * 0.65, far * 1.1))
        mesh.flat(east, north, -0.04, ((east.0 / feet, east.1 / feet), (north.0 / feet, north.1 / feet)), brush)
    }

    /// A road or a water going on from where it crosses the edge; its picture is twice as long as wide. A water
    /// as wide as the edge is open water, which has no far bank.
    private func run(_ run: Wire.SeatRun, into mesh: inout Mesh) {
        let open = openWater(run)
        if let bank = open == nil ? run : bank(run) { strip(bank, into: &mesh) }
        guard let open, let (east, north) = past(run.edge, open, Self.reach) else { return }
        // The sheet's own water is laid from its upper left corner, and this goes on from it.
        let feet = 32.0, brush = Mesh.Brush(picture: .own(.sea), mode: .strip, casts: false, shade: .none, flat: true)
        func over(_ range: Mesh.Range, _ from: Double) -> Mesh.Range { ((range.0 - from) / feet, (range.1 - from) / feet) }
        mesh.flat(east, north, -0.01, (over(east, frame.westFt), over(north, frame.northFt)), brush)
    }

    private func strip(_ run: Wire.SeatRun, into mesh: inout Mesh) {
        // The picture runs from south to north.
        let turned = run.edge == .east || run.edge == .west
        let brush = Mesh.Brush(
            picture: .own(run.kind == .water ? .creek : .road), mode: .strip, casts: false, shade: .none, flat: true, turned: turned)
        let wide = max(run.toFt - run.fromFt, 1)
        // The picture's soft sides lie outside the road, so that they meet the grass.
        let soft = (run.fromFt - wide * 0.08, run.toFt + wide * 0.08)
        guard let (east, north) = past(run.edge, soft, Self.reach / 2) else { return }
        let copies = Self.reach / 2 / (wide * 2)
        mesh.flat(east, north, -0.02, turned ? ((0, copies), (0, 1)) : ((0, 1), (0, copies)), brush)
    }

    /// The land past an edge, between two points along it; it begins a little inside, under the melting sheet.
    private func past(_ edge: Wire.SeatEdge, _ along: Mesh.Range, _ long: Double) -> (east: Mesh.Range, north: Mesh.Range)? {
        let under = Self.melts
        switch edge {
        case .north: return (along, (frame.northFt - under, frame.northFt - under + long))
        case .south: return (along, (frame.southFt + under - long, frame.southFt + under))
        case .east: return ((frame.eastFt - under, frame.eastFt - under + long), along)
        case .west: return ((frame.westFt + under - long, frame.westFt + under), along)
        case .unknown: return nil
        }
    }

    /// An edge's two corners, from west to east or from south to north, and which edge each leads to.
    private func corners(_ edge: Wire.SeatEdge) -> (low: (Double, Wire.SeatEdge), high: (Double, Wire.SeatEdge)) {
        edge == .east || edge == .west
            ? ((frame.southFt, .south), (frame.northFt, .north)) : ((frame.westFt, .west), (frame.eastFt, .east))
    }

    private func covers(_ run: Wire.SeatRun) -> Bool {
        let ends = corners(run.edge)
        return run.kind == .water && run.fromFt <= ends.low.0 && run.toFt >= ends.high.0
    }

    /// From where to where along the edge a water is open: all along it, or from its bank on round the corner
    /// of an edge that is open water. A creek or a road is never that.
    private func openWater(_ run: Wire.SeatRun) -> Mesh.Range? {
        if covers(run) { return (-Self.reach, Self.reach) }
        guard run.kind == .water else { return nil }
        let ends = corners(run.edge), soft = Self.bank * 0.2
        let open = model.around.runs.filter(covers).map(\.edge)
        if run.fromFt <= ends.low.0, open.contains(ends.low.1) { return (-Self.reach, run.toFt - soft) }
        if run.toFt >= ends.high.0, open.contains(ends.high.1) { return (run.fromFt + soft, Self.reach) }
        return nil
    }

    /// The side of open water that is its shore, as wide as the creek's picture needs for a bank; none where
    /// the water is as wide as the edge.
    private func bank(_ run: Wire.SeatRun) -> Wire.SeatRun? {
        if covers(run) { return nil }
        let low = run.fromFt <= corners(run.edge).low.0
        let (from, to) = low ? (max(run.fromFt, run.toFt - Self.bank), run.toFt) : (run.fromFt, min(run.toFt, run.fromFt + Self.bank))
        return .init(edge: run.edge, fromFt: from, kind: run.kind, toFt: to)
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
            let (from, to) = openWater(run) ?? (run.fromFt, run.toFt)
            return past > -room && along > min(from, run.fromFt) - room && along < max(to, run.toFt) + room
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
        guard model.around.land != .water, model.around.land != .indoors else { return }
        let brush = Mesh.Brush(picture: .own(.grass), mode: .grass, casts: false, sway: 0.34)
        // The farthest first: a tuft's soft edges lie over what is behind it.
        for tuft in (meadowTufts() + tuftsAtFeet()).sorted(by: { $0.at.north > $1.at.north }) {
            let part = Double(tuft.kind) / 4
            let foot = (tuft.at.east - tuft.tall / 2, tuft.at.east + tuft.tall / 2, tuft.at.north)
            // Leaning back from the eye, so that it is seen from the side and from above.
            mesh.upright(foot, tuft.tall * 0.72, ((part, part + 0.25), (0, 1)), brush, lean: tuft.tall * 0.58)
        }
    }

    private mutating func tuft(_ east: Double, _ north: Double, _ low: Double, _ high: Double) -> Tuft {
        Tuft(at: (east, north), tall: low + chance.next() * (high - low), kind: min(Int(chance.next() * 4), 3))
    }

    private mutating func meadowTufts() -> [Tuft] {
        let (west, south) = (frame.westFt - 55, frame.southFt - 45)
        var tufts: [Tuft] = []
        for _ in 0..<520 {
            let (east, north) = (west + chance.next() * (frame.eastFt + 55 - west), south + chance.next() * (frame.northFt + 60 - south))
            let tuft = tuft(east, north, 2, 3.6)
            let inside = east > frame.westFt - 1 && east < frame.eastFt + 1 && north > frame.southFt - 1 && north < frame.northFt + 1
            if !inside, !runs(east, north, 1) { tufts.append(tuft) }
        }
        return tufts
    }

    /// Where nobody treads: at the corners of houses and piles, and here and there along a hedge.
    private mutating func tuftsAtFeet() -> [Tuft] {
        var tufts: [Tuft] = []
        for solid in model.solids {
            switch solid {
            case .house(let house): atCorners(house.footprintFt, into: &tufts)
            case .box(let box) where !stands(box): continue
            case .box(let box): atCorners(box.footprintFt, into: &tufts)
            case .line(let line):
                for (one, two) in zip(line.pointsFt, line.pointsFt.dropFirst()) where one.count == 2 && two.count == 2 {
                    let many = Int(hypot(two[0] - one[0], two[1] - one[1]) / 5)
                    for _ in 0..<many where chance.next() < 0.6 {
                        let along = chance.next()
                        let (east, north) = (one[0] + (two[0] - one[0]) * along, one[1] + (two[1] - one[1]) * along)
                        tufts.append(tuft(east, north - line.thickFt / 2 - 0.3, 1.5, 2.6))
                    }
                }
            case .board, .unknown: continue
            }
        }
        return tufts
    }

    /// Whether a thing has stood long enough for grass: not one a hand sets down, a lantern, and not one on
    /// wheels or legs, whose sides are cut from their picture.
    private func stands(_ box: Wire.SeatSolid.BoxBody) -> Bool {
        let spots = box.footprintFt.compactMap(Solids.spot), (easts, norths) = (spots.map(\.east), spots.map(\.north))
        let wide = max((easts.max() ?? 0) - (easts.min() ?? 0), (norths.max() ?? 0) - (norths.min() ?? 0))
        return wide >= 1.2 && model.skins[box.skin]?.cut != true
    }

    private mutating func atCorners(_ outline: [[Double]], into tufts: inout [Tuft]) {
        let spots = outline.compactMap(Solids.spot)
        let middle = spots.reduce((east: 0.0, north: 0.0)) {
            ($0.east + $1.east / Double(spots.count), $0.north + $1.north / Double(spots.count))
        }
        for spot in spots where !touched(spot, outline) {
            let (east, north) = (spot.east < middle.east ? -1.0 : 1, spot.north < middle.north ? -1.0 : 1)
            for _ in 0..<2 {
                tufts.append(tuft(spot.east + east * (0.2 + chance.next()), spot.north + north * 0.4 - chance.next() * 1.2, 1.5, 2.8))
            }
        }
    }

    /// Whether another pile or house stands right at this corner: nothing grows in the joint of two, and the
    /// stones round a well are a ring of such joints.
    private func touched(_ spot: Solids.Spot, _ own: [[Double]]) -> Bool {
        model.solids.contains { solid in
            let other: [[Double]]
            switch solid {
            case .house(let house): other = house.footprintFt
            case .box(let box): other = box.footprintFt
            case .line, .board, .unknown: return false
            }
            return other != own && Solids.near(spot, other.compactMap(Solids.spot), within: 0.3)
        }
    }

    /// A tuft of grass; the picture has four kinds.
    private struct Tuft {
        let at: Solids.Spot
        let tall: Double
        let kind: Int
    }

    /// How far behind the place each sheet of mist hangs, and how high it reaches.
    static let mist: [(past: Double, tall: Double)] = [(20, 17), (35.5, 20), (54.5, 23), (79.5, 26), (107.5, 30)]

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

    /// A cut-out that stands on the ground across the view, its top leaning back to the north by `lean` feet.
    mutating func upright(
        _ foot: (left: Double, right: Double, north: Double), _ tall: Double, _ over: (Range, Range), _ brush: Brush, lean: Double = 0
    ) {
        face(
            [
                (Point(foot.left, foot.north), (over.0.0, over.1.0)), (Point(foot.right, foot.north), (over.0.1, over.1.0)),
                (Point(foot.right, foot.north + lean, tall), (over.0.1, over.1.1)),
                (Point(foot.left, foot.north + lean, tall), (over.0.0, over.1.1)),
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
