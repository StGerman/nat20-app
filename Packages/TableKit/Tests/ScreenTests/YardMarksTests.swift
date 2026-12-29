import Foundation
import Testing

@testable import Screen
@testable import Seat

/// What is heard or seen in the yard (nat20-table AGT-209), on the table's own tape: a hare's squeal by the
/// woodpile, two wolves that run to it and one that only looks, their loss of interest, and its end.
@Suite struct YardMarksTests {
    /// The tape's screens in order. It holds no `hello` of its own.
    private func views() throws -> [PageView] {
        let tape = try ([Self.hello] + Goldens.lines("marks-tape.jsonl")).reduce(into: Data()) { $0 += $1 + [10] }
        var view = PageView()
        return try Tape.read(tape).map(Action.init).map { action in
            view = view.reduce(action)
            return view
        }
    }

    /// The yard each time it changed.
    private func yards() throws -> [Yard] {
        try views().reduce(into: []) { yards, view in
            if case .yard(let yard) = view.lens(), yards.last != yard { yards.append(yard) }
        }
    }

    private static let hello = Data(
        #"{"message":{"type":"hello","wire":1,"hash":"\#(Wire.hash)","run":"r","language":"en","handle":"bren","title":""}}"#.utf8)

    private func wolf(_ number: Int, _ yard: Yard) throws -> YardToken {
        try #require(yard.who.first { $0.handle == "wolf_\(number)" })
    }

    @Test func aSquealStandsInTheYardWithWhoMindsItAndWhoRan() throws {
        let yards = try yards()
        try #require(yards.count == 4)
        #expect(yards[0].marks == nil)
        #expect(yards[0].who.allSatisfy { $0.heed == nil && $0.way == nil })
        let yard = yards[1]
        let squeal = try #require(yard.marks?.first)
        #expect(squeal.name == "a hare's squeal" && squeal.heard)
        let looks = try wolf(3, yard)
        #expect(looks.way == nil)
        let heed = try #require(looks.heed)
        #expect(heed.mark == "a hare's squeal")
        // From the kennel the woodpile lies west and a little south: left and down on the screen.
        #expect(heed.dx < -0.99 && heed.dy > 0)
        let ran = try wolf(1, yard)
        #expect(ran.heed != nil)
        let way = try #require(ran.way)
        #expect(way.x == yards[0].who.first { $0.handle == "wolf_1" }.map { $0.x + yard.me.x - yards[0].me.x })
        #expect(yard.who.first { $0.handle == "kit" }?.heed == nil && yard.me.heed == nil)
    }

    @Test func theyLoseInterestAndThenItIsGone() throws {
        let yards = try yards()
        try #require(yards.count == 4)
        #expect(yards[2].marks?.count == 1)
        #expect(yards[2].who.allSatisfy { $0.heed == nil })
        #expect(try wolf(1, yards[2]).way != nil)
        #expect(yards[3].marks == nil)
        #expect(yards[3].who.allSatisfy { $0.way == nil })
    }

    /// Three wolves shoulder to shoulder, all looking down at a mark: no name lies under an arrow, on a
    /// token or on another name.
    @Test func aCrowdedYardKeepsNamesOffArrowsAndMarks() throws {
        let spot = { (x: Double, y: Double) in #"{"x_ft":\#(x),"y_ft":\#(y),"z_ft":0}"# }
        let positions = """
            {"me":\(spot(0, 0)),"creatures":{"kit":\(spot(5, 0)),"wolf_1":\(spot(20, 16)),"wolf_2":\(spot(27, 16)),
            "wolf_3":\(spot(34, 16))},"anchors":[],"marks":[{"handle":"squeal","name":"a squeal","kind":"sound",
            "position_ft":\(spot(27, 5)),"noticed":["wolf_1","wolf_2","wolf_3"]}]}
            """
        let view = try #require(views().last)
        let yard = view.yard(try JSONValue(parsing: Data(positions.utf8)))
        for wolf in yard.who where wolf.handle.hasPrefix("wolf") {
            let heed = try #require(wolf.heed)
            #expect(heed.dy > 0)
            // The arrow takes the room below the token, so its name goes above.
            if wolf.handle == "wolf_2" { #expect(wolf.label.y < wolf.y) }
            let arrow = (x: wolf.x + heed.dx * 2.5, y: wolf.y + heed.dy * 2.5)
            #expect(abs(wolf.label.y - arrow.y) > 0.8 || abs(wolf.label.x - arrow.x) > 0.8)
        }
    }
}
