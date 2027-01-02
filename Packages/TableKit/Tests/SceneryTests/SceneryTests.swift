import Foundation
import Testing

@testable import Scenery
@testable import Screen
@testable import Seat

/// The model's faces and the eye's matrix, with no picture drawn.
@Suite struct SceneryTests {
    /// The chip's matrix and the page's own sums put a spot on the same point.
    @Test(arguments: [0.0, 0.4, 1]) func aTokenAndTheGroundUnderItNeverPart(_ side: Double) {
        var eye = Eye(target: GroundSpot(east: 6, north: 21), page: CGSize(width: 430, height: 932), top: 110, dock: 190)
        (eye.side, eye.zoom) = (side, 1.3)
        for (spot, up) in [(GroundSpot(east: -20, north: 40), 0.0), (GroundSpot(east: 12, north: 8), 7), (eye.target, 0)] {
            let at = eye.matrix * SIMD4(Float(spot.east), Float(up), Float(-spot.north), 1)
            let point = eye.point(spot, up: up)
            #expect(abs(Double(at.x / at.w + 1) * 215 - point.x) < 0.01)
            #expect(abs(Double(1 - at.y / at.w) * 466 - point.y) < 0.01)
            #expect((0...1).contains(at.z / at.w))
        }
    }

    @Test func theSunSeesTheWholePlaceAndItsTrees() {
        let sun = SunSight(toward: Hour.evening.sun, middle: [0, 0, -22], wide: 110)
        for corner in [SIMD4<Float>(-54, 0, 18, 1), [54, 0, -62, 1], [0, 16, -45, 1], [30, 28, -75, 1]] {
            let at = sun.matrix * corner
            #expect(abs(at.x) <= 1 && abs(at.y) <= 1 && (0...1).contains(at.z))
        }
        // What is nearer the sun lies nearer in its map.
        let (high, low) = (SIMD4<Float>(0, 10, -22, 1), SIMD4<Float>(0, 0, -22, 1))
        #expect((sun.matrix * high).z < (sun.matrix * low).z)
    }

    private struct Corner {
        let at: SIMD3<Float>
        let facing: SIMD3<Float>
        let over: SIMD2<Float>
    }

    private func corners(_ mesh: Mesh, _ which: (Piece) -> Bool) -> [Corner] {
        mesh.pieces.filter(which).flatMap { piece in
            (piece.first..<piece.first + piece.count).map { index in
                let all = Array(mesh.corners[index * Mesh.stride..<(index + 1) * Mesh.stride])
                return Corner(at: [all[0], all[1], all[2]], facing: [all[3], all[4], all[5]], over: [all[6], all[7]])
            }
        }
    }

    /// How many times its picture goes across and up a face.
    private func times(_ face: [Corner]) -> SIMD2<Float> { face.reduce(.zero) { pointwiseMax($0, $1.over) } }

    private func near(_ one: SIMD2<Float>, _ two: SIMD2<Float>) -> Bool {
        let apart = one - two
        return (apart * apart).sum() < 1e-4
    }

    private func place(_ land: String = "meadow") throws -> Place {
        try Place(Yards.small(land), tall: ["skins/w/roof.webp": 0.5, "skins/w/planks.webp": 2])
    }

    @Test func everyFaceOfAHouseLooksOutAndItsRoofIsAPieceOfItsOwn() throws {
        let mesh = try place().mesh
        let walls = corners(mesh) { $0.owner == .init(solid: 0, roof: false) }
        #expect(walls.count == 2 * 6 + 2 * 9)
        let middle = SIMD3<Float>(-5.5, 0, -52.5)
        for wall in walls {
            let outward: Float = ((wall.at - middle) * wall.facing).sum()
            #expect(outward > 0 && abs(wall.facing.y) < 0.001)
        }
        #expect(walls.map(\.at.y).max() == 16.5)
        let roof = corners(mesh) { $0.owner == .init(solid: 0, roof: true) }
        #expect(roof.count == 12 && roof.allSatisfy { $0.facing.y > 0.5 })
        // It hangs over the walls, and its picture covers 20 feet across and 10 up.
        #expect(roof.map(\.at.x).min() == -31.8)
        #expect(near(times(roof), [2.63, 1.1266]))
    }

    @Test func aSkinRepeatsOverAFaceOrIsStretchedOnce() throws {
        let mesh = try place().mesh
        let pile = corners(mesh) { $0.owner?.solid == 2 }
        #expect(pile.count == 4 * 6 + 6)
        let front = pile.filter { $0.facing.z > 0.9 }
        #expect(near(times(front), [2.6667, 0.6667]))
        let wheel = corners(mesh) { $0.owner?.solid == 4 }
        #expect(wheel.count == 6 && near(times(wheel), [1, 1]))
    }

    @Test func theLandGoesOnPastTheEdgeAndNothingStandsInTheRoad() throws {
        let mesh = try place().mesh
        // The hedge that ends on the edge runs on past it, and gives way to nobody there.
        let hedge = corners(mesh) { $0.picture == .art("skins/w/hedge.webp") && $0.owner == nil }
        #expect(hedge.map(\.at.x).min() == -185 && hedge.map(\.at.x).max() == -55)
        let trees = corners(mesh) { $0.picture == .own(.trees) }
        #expect(!trees.isEmpty)
        for tree in trees {
            #expect(!(abs(tree.at.x) < 52 && tree.at.z > -62.5), "no tree stands in the place")
            #expect(!(tree.at.x > -43 && tree.at.x < -39 && tree.at.z < -62.5), "no tree stands in the race")
        }
        #expect(mesh.pieces.contains { $0.picture == .own(.road) } && mesh.pieces.contains { $0.picture == .own(.creek) })
        #expect(mesh.pieces.last?.mode == .mist)
    }

    /// Its soft sides lie along the road, whichever edge it crosses.
    @Test(arguments: ["north", "south", "east", "west"]) func aRoadGoesOnLengthwise(_ edge: String) throws {
        let mesh = try Place(Yards.small(road: edge), tall: [:]).mesh
        let road = corners(mesh) { $0.picture == .own(.road) }
        let sideways = edge == "east" || edge == "west"
        #expect(road.count == 6)
        for corner in road {
            let across = sideways ? -corner.at.z : corner.at.x
            #expect(corner.over.x == (across < 0 ? 0 : 1))
        }
        #expect(times(road).y > 1)
    }

    /// A water as wide as the edge has no far bank: it goes on round both corners, to the shore at the sides.
    @Test func openWaterGoesRoundTheCorners() throws {
        let runs = """
            ,{"kind":"water","edge":"south","from_ft":-55,"to_ft":52.5},{"kind":"water","edge":"west","from_ft":-18,"to_ft":2}
            """
        let mesh = try Place(Yards.small(road: "east", runs: runs), tall: [:]).mesh
        let sea = corners(mesh) { $0.picture == .own(.sea) }
        #expect(sea.count == 12)
        let (south, west) = (sea[..<6], sea[6...])
        #expect(south.map(\.at.x).min() == -300 && south.map(\.at.x).max() == 300 && south.map { -$0.at.z }.max() == -14)
        #expect(west.map(\.at.x).max() == -51 && west.map { -$0.at.z }.min() == -300 && west.map { -$0.at.z }.max() == 0)
        // It is one picture with the sheet's, and no grass stands in it.
        for corner in sea { #expect(near(corner.over, [(corner.at.x + 55) / 32, (-corner.at.z - 62.5) / 32])) }
        #expect(!corners(mesh) { $0.picture == .own(.grass) }.contains { -$0.at.z < -19 })
        // The creek in the north has its banks, and the sea its shore in the west.
        let banks = corners(mesh) { $0.picture == .own(.creek) }
        #expect(banks.count == 12 && banks[6...].map { -$0.at.z }.min().map { $0 > -9 } == true)
    }

    @Test func aRoomHasNothingAroundIt() throws {
        let mesh = try place("indoors").mesh
        #expect(mesh.corners.count / Mesh.stride < 150)
        #expect(mesh.pieces.allSatisfy { if case .art = $0.picture { true } else { false } })
        let meadow = Wire.SeatAround(land: .meadow, runs: [])
        #expect(Hour.of(.day, in: .init(land: .indoors, runs: [])) == .room && Hour.of(.night, in: meadow) == .night)
        // Its sheet is clear past the walls: the dark behind it is one colour, in both themes.
        #expect(mesh.pieces.last?.mode == .strip)
        let dark = Hour.room.backdrop(darkTheme: false)
        #expect(dark == Hour.room.backdrop(darkTheme: true))
        #expect(near(SIMD2(dark.x, dark.z), [0x17 / 255, 0x0F / 255]))
    }

    /// A room with water past all its edges is a ship's hold: the sea goes on round it, dark at any hour.
    @Test func aHoldStandsInTheSea() throws {
        let sides = [("north", -55, 52.5), ("south", -55, 52.5), ("west", -18, 62.5), ("east", -18, 62.5)]
        let runs = sides.map { #"{"kind":"water","edge":"\#($0)","from_ft":\#($1),"to_ft":\#($2)}"# }.joined(separator: ",")
        let hold = try Place(Yards.small("indoors", runs: runs), tall: [:])
        let sea = corners(hold.mesh) { $0.picture == .own(.sea) }
        #expect(sea.count == 24)
        #expect(sea.map(\.at.x).min() == -351 && sea.map(\.at.x).max() == 348.5 && (sea.map { -$0.at.z }.max() ?? 0) > 300)
        for other in [Picture.Own.meadow, .trees, .grass, .creek] {
            #expect(!hold.mesh.pieces.contains { $0.mode != .mist && $0.picture == .own(other) })
        }
        #expect(Hour.of(.day, in: hold.model.around) == .night)
    }

    /// The stones round a well are boxes corner to corner: grass grows at a free corner, never in a joint.
    @Test func nothingGrowsInTheJointOfTwoStones() throws {
        let beside = """
            ,{"shape":"box","footprint_ft":[[-21,33],[-13,33],[-13,36],[-21,36]],"height_ft":4,"skin":"planks"}
            """
        func grass(_ more: String, at east: Float) throws -> Int {
            let mesh = try Place(Yards.small(more: more), tall: [:]).mesh
            let tufts = corners(mesh) { $0.picture == .own(.grass) }
            return stride(from: 0, to: tufts.count, by: 6).filter { first in
                let middle = tufts[first..<(first + 6)].reduce(SIMD2<Float>()) { $0 + SIMD2($1.at.x, $1.at.z) / 6 }
                return abs(middle.x - east) < 1.5 && middle.y < -30 && middle.y > -39
            }.count
        }
        #expect(try grass("", at: -21) == 4)
        #expect(try grass(beside, at: -21) == 0)
        #expect(try grass(beside, at: -29) == 4 && grass(beside, at: -13) == 4)
        // A lantern was set down today, and a bed stands on wheels cut from its sides' picture.
        func thing(_ wide: Double, _ skin: String) -> String {
            #",{"shape":"box","footprint_ft":[[40,33],[\#(40 + wide),33],[\#(40 + wide),36],[40,36]],"height_ft":2,"skin":"\#(skin)"}"#
        }
        #expect(try grass(thing(4, "planks"), at: 40) == 4 && grass(thing(4, "wheel"), at: 40) == 0)
        let lantern = #",{"shape":"box","footprint_ft":[[40,33],[40.9,33],[40.9,33.9],[40,33.9]],"height_ft":1.3,"skin":"planks"}"#
        #expect(try grass(lantern, at: 40) == 0)
    }

    @Test func thePlaceIsTheSameEveryTimeItOpens() throws {
        #expect(try place().mesh.corners == place().mesh.corners)
    }

    @Test func theGroundIsDarkerUnderAWall() throws {
        let shade = try FootShade(Yards.small())
        func at(_ east: Double, _ north: Double) -> UInt8 {
            shade.values[Int((62.5 - north) * 2) * shade.width + Int((east + 55) * 2)]
        }
        #expect(shade.width == 215 && shade.height == 161)
        #expect(at(0, 20) == 255)
        #expect(at(-10, 44.5) < 130 && at(-10, 41) > at(-10, 44))
    }
}
