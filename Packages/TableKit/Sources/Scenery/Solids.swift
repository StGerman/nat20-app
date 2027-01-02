import Foundation
import Seat

/// What stands in the place, as the table's model has it, made into faces (nat20-table decision 0184).
struct Solids {
    let model: Wire.SeatModel
    /// How tall each skin's picture is for its width, by its art path.
    let tall: [String: Double]

    typealias Spot = (east: Double, north: Double)

    func build(into mesh: inout Mesh) {
        for (index, solid) in model.solids.enumerated() {
            switch solid {
            case .house(let house): add(house, index, to: &mesh)
            case .line(let line): add(line, index, to: &mesh)
            case .box(let box):
                let outline = box.footprintFt.compactMap(Self.spot)
                guard let side = brush(box.skin, index), let top = brush(box.top ?? box.skin, index) else { continue }
                prism(outline, box.heightFt, side, top, to: &mesh)
            case .board(let board): add(board, index, to: &mesh)
            case .unknown: continue
            }
        }
    }

    static func spot(_ pair: [Double]) -> Spot? { pair.count == 2 ? (pair[0], pair[1]) : nil }

<<<<<<< HEAD
=======
    /// Whether the spot lies in the outline or that near one of its sides.
    static func near(_ spot: Spot, _ outline: [Spot], within feet: Double) -> Bool {
        var inside = false
        for (one, two) in zip(outline, outline.dropFirst() + outline.prefix(1)) {
            let (east, north) = (two.east - one.east, two.north - one.north)
            let along = ((spot.east - one.east) * east + (spot.north - one.north) * north) / max(east * east + north * north, 1e-9)
            let on = min(max(along, 0), 1)
            if hypot(one.east + east * on - spot.east, one.north + north * on - spot.north) <= feet { return true }
            let crosses = (one.north > spot.north) != (two.north > spot.north)
            if crosses, spot.east < one.east + east * (spot.north - one.north) / north { inside.toggle() }
        }
        return inside
    }

>>>>>>> app/rooms-in-their-own-dark
    /// A skin and how it is laid on.
    private struct Skinned {
        var brush: Mesh.Brush
        /// How many feet one copy covers, across and up; nil when it is stretched over the face once.
        let span: (across: Double, high: Double)?
        /// The picture repeats along a wall only, and is stretched to its height.
        var lengthwise = false
    }

    private func brush(_ name: String, _ solid: Int?, roof: Bool = false) -> Skinned? {
        guard let skin = model.skins[name] else { return nil }
        let brush = Mesh.Brush(picture: .art(skin.art), mode: skin.cut ? .cut : .solid, owner: solid.map { .init(solid: $0, roof: roof) })
        return Skinned(brush: brush, span: skin.spanFt.map { ($0, $0 * (tall[skin.art] ?? 1)) })
    }

    // MARK: Faces

    /// An upright face over a line, from its left end to its right as seen from outside, and from one height
    /// up to another.
    private func wall(_ ends: (Spot, Spot), _ rise: (low: Double, high: Double), _ skin: Skinned, to mesh: inout Mesh) {
        let long = hypot(ends.1.east - ends.0.east, ends.1.north - ends.0.north)
        let across = skin.span.map { long / $0.across } ?? 1
        let up = skin.lengthwise ? 1 : skin.span.map { (rise.high - rise.low) / $0.high } ?? 1
        mesh.face(
            [
                (Point(ends.0.east, ends.0.north, rise.low), (0, 0)), (Point(ends.1.east, ends.1.north, rise.low), (across, 0)),
                (Point(ends.1.east, ends.1.north, rise.high), (across, up)), (Point(ends.0.east, ends.0.north, rise.high), (0, up)),
            ], skin.brush)
    }

    private func prism(_ outline: [Spot], _ high: Double, _ side: Skinned, _ top: Skinned, to mesh: inout Mesh) {
        // Seen from outside a wall runs from left to right when the outline goes round against the clock.
        let round = Self.area(outline) < 0 ? outline.reversed() : outline
        guard round.count > 2 else { return }
        for (one, two) in zip(round, round.dropFirst() + round.prefix(1)) { wall((one, two), (0, high), side, to: &mesh) }
        let (west, south) = (round.map(\.east).min() ?? 0, round.map(\.north).min() ?? 0)
        let (wide, deep) = ((round.map(\.east).max() ?? 1) - west, (round.map(\.north).max() ?? 1) - south)
        let span = top.span ?? (max(wide, 0.01), max(deep, 0.01))
        mesh.face(
            round.map { (Point($0.east, $0.north, high), (($0.east - west) / span.across, ($0.north - south) / span.high)) }, top.brush)
    }

    static func area(_ outline: [Spot]) -> Double {
        zip(outline, outline.dropFirst() + outline.prefix(1)).reduce(0) { $0 + $1.0.east * $1.1.north - $1.1.east * $1.0.north } / 2
    }

    // MARK: A house

    /// How far the roof hangs over its walls, in feet.
    private static let eaves = 0.8

    private func add(_ house: Wire.SeatSolid.HouseBody, _ solid: Int, to mesh: inout Mesh) {
        let at = house.footprintFt.compactMap(Self.spot)
        guard at.count == 4, let walls = brush(house.walls, solid), let gable = brush(house.gable, solid),
            let roof = brush(house.roof, solid, roof: true)
        else { return }
        // The ridge runs along the first edge, whichever way round the corners go.
        let round = Self.area(at) < 0 ? [at[1], at[0], at[3], at[2]] : at
        wall((round[0], round[1]), (0, house.wallFt), walls, to: &mesh)
        wall((round[2], round[3]), (0, house.wallFt), walls, to: &mesh)
        end((round[1], round[2]), house, gable, to: &mesh)
        end((round[3], round[0]), house, gable, to: &mesh)
        slope((round[0], round[1]), (round[3], round[2]), house, roof, to: &mesh)
        slope((round[2], round[3]), (round[1], round[0]), house, roof, to: &mesh)
    }

    /// The wall under a gable: its picture covers the box around it.
    private func end(_ ends: (Spot, Spot), _ house: Wire.SeatSolid.HouseBody, _ skin: Skinned, to mesh: inout Mesh) {
        let long = hypot(ends.1.east - ends.0.east, ends.1.north - ends.0.north)
        let (across, up) = (skin.span.map { long / $0.across } ?? 1, skin.span.map { house.ridgeFt / $0.high } ?? 1)
        let eave = house.wallFt / house.ridgeFt * up
        let middle = Self.half(ends.0, ends.1)
        mesh.face(
            [
                (Point(ends.0.east, ends.0.north), (0, 0)), (Point(ends.1.east, ends.1.north), (across, 0)),
                (Point(ends.1.east, ends.1.north, house.wallFt), (across, eave)),
                (Point(middle.east, middle.north, house.ridgeFt), (across / 2, up)),
                (Point(ends.0.east, ends.0.north, house.wallFt), (0, eave)),
            ], skin.brush)
    }

    /// One side of the roof, from the eaves over `edge` up to the ridge half way to the edge behind.
    private func slope(
        _ edge: (Spot, Spot), _ behind: (Spot, Spot), _ house: Wire.SeatSolid.HouseBody, _ skin: Skinned, to mesh: inout Mesh
    ) {
        let ridge = (Self.half(edge.0, behind.0), Self.half(edge.1, behind.1))
        let long = max(hypot(edge.1.east - edge.0.east, edge.1.north - edge.0.north), 0.01)
        let along = ((edge.1.east - edge.0.east) / long * Self.eaves, (edge.1.north - edge.0.north) / long * Self.eaves)
        let run = max(hypot(ridge.0.east - edge.0.east, ridge.0.north - edge.0.north), 0.01)
        let over = Self.eaves / run
        /// A point of the slope: at which end, and how far down from the ridge, the wall being at 1.
        func point(_ end: (foot: Spot, top: Spot), _ out: Double, _ down: Double) -> Point {
            Point(
                end.top.east + (end.foot.east - end.top.east) * down + along.0 * out,
                end.top.north + (end.foot.north - end.top.north) * down + along.1 * out,
                house.ridgeFt - (house.ridgeFt - house.wallFt) * down)
        }
        let high = hypot(run, house.ridgeFt - house.wallFt) * (1 + over)
        let (across, up) = (skin.span.map { (long + 2 * Self.eaves) / $0.across } ?? 1, skin.span.map { high / $0.high } ?? 1)
        mesh.face(
            [
                (point((edge.0, ridge.0), -1, 1 + over), (0, 0)), (point((edge.1, ridge.1), 1, 1 + over), (across, 0)),
                (point((edge.1, ridge.1), 1, 0), (across, up)), (point((edge.0, ridge.0), -1, 0), (0, up)),
            ], skin.brush)
    }

    private static func half(_ one: Spot, _ two: Spot) -> Spot { ((one.east + two.east) / 2, (one.north + two.north) / 2) }

    // MARK: Along a line

    /// `solid` is nil for what runs on past the place's edge.
    func add(_ line: Wire.SeatSolid.LineBody, _ solid: Int?, to mesh: inout Mesh) {
        guard var skin = brush(line.skin, solid) else { return }
        skin.lengthwise = true
        let points = line.pointsFt.compactMap(Self.spot)
        for (one, two) in zip(points, points.dropFirst()) {
            if skin.brush.mode == .cut {
                hedge((one, two), line, skin, to: &mesh)
            } else {
                slab((one, two), (0, line.heightFt), line.thickFt, skin, to: &mesh)
            }
        }
    }

    /// A thing cut from its picture that runs along a line, a hedge: a side to the front and one behind,
    /// with its own leaves over the gap between them, a little below the tops.
    private func hedge(_ ends: (Spot, Spot), _ line: Wire.SeatSolid.LineBody, _ skin: Skinned, to mesh: inout Mesh) {
        let sides = Self.sides(ends, line.thickFt)
        var leaves = skin
        leaves.brush.sway = 0.11
        wall(sides.near, (0, line.heightFt * 0.93), leaves, to: &mesh)
        wall(sides.far, (0, line.heightFt), leaves, to: &mesh)
        let across = hypot(ends.1.east - ends.0.east, ends.1.north - ends.0.north) / (skin.span?.across ?? line.heightFt * 4)
        var top = skin.brush
        top.mode = .solid
        let up = line.heightFt * 0.74
        mesh.face(
            [
                (Point(sides.near.0.east, sides.near.0.north, up), (0, 0.2)),
                (Point(sides.near.1.east, sides.near.1.north, up), (across, 0.2)),
                (Point(sides.far.0.east, sides.far.0.north, up), (across, 0.55)),
                (Point(sides.far.1.east, sides.far.1.north, up), (0, 0.55)),
            ], top)
    }

    /// The two sides of a thing that runs along a line, each from left to right as seen from outside.
    private static func sides(_ ends: (Spot, Spot), _ thick: Double) -> (near: (Spot, Spot), far: (Spot, Spot)) {
        let long = max(hypot(ends.1.east - ends.0.east, ends.1.north - ends.0.north), 0.001)
        let out = ((ends.1.north - ends.0.north) / long * thick / 2, -(ends.1.east - ends.0.east) / long * thick / 2)
        func beside(_ at: Spot, _ by: Double) -> Spot { (at.east + out.0 * by, at.north + out.1 * by) }
        return ((beside(ends.0, 1), beside(ends.1, 1)), (beside(ends.1, -1), beside(ends.0, -1)))
    }

    private func add(_ board: Wire.SeatSolid.BoardBody, _ solid: Int, to mesh: inout Mesh) {
        guard let one = Self.spot(board.fromFt), let two = Self.spot(board.toFt), let skin = brush(board.skin, solid) else { return }
        slab((one, two), (board.baseFt, board.baseFt + board.heightFt), board.thickFt, skin, to: &mesh)
    }

    /// An upright slab; with no thickness, one face that is seen from both its sides.
    private func slab(_ ends: (Spot, Spot), _ up: (Double, Double), _ thick: Double, _ skin: Skinned, to mesh: inout Mesh) {
        guard thick > 0 else { return wall(ends, up, skin, to: &mesh) }
        let sides = Self.sides(ends, thick)
        wall(sides.near, up, skin, to: &mesh)
        wall(sides.far, up, skin, to: &mesh)
        // A cut picture has no edge to give its sides and its top.
        guard skin.brush.mode != .cut else { return }
        edge(sides, up, skin, to: &mesh)
    }

    /// The two ends and the top of a slab: a strip of its picture as wide as the slab is thick.
    private func edge(
        _ sides: (near: (Spot, Spot), far: (Spot, Spot)), _ up: (Double, Double), _ skin: Skinned, to mesh: inout Mesh
    ) {
        let long = hypot(sides.near.1.east - sides.near.0.east, sides.near.1.north - sides.near.0.north)
        let thick = hypot(sides.far.1.east - sides.near.0.east, sides.far.1.north - sides.near.0.north)
        let part = thick / (skin.span?.across ?? max(long, thick))
        for ends in [(sides.near.1, sides.far.0), (sides.far.1, sides.near.0)] {
            mesh.face(
                [
                    (Point(ends.0.east, ends.0.north, up.0), (0, 0)), (Point(ends.1.east, ends.1.north, up.0), (part, 0)),
                    (Point(ends.1.east, ends.1.north, up.1), (part, 1)), (Point(ends.0.east, ends.0.north, up.1), (0, 1)),
                ], skin.brush)
        }
        let across = skin.span.map { long / $0.across } ?? 1
        mesh.face(
            [
                (Point(sides.near.0.east, sides.near.0.north, up.1), (0, 1 - part)),
                (Point(sides.near.1.east, sides.near.1.north, up.1), (across, 1 - part)),
                (Point(sides.far.0.east, sides.far.0.north, up.1), (across, 1)),
                (Point(sides.far.1.east, sides.far.1.north, up.1), (0, 1)),
            ], skin.brush)
    }
}
