import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The model's own half of "Who's where": the eye's geometry, a crowd on one spot, and the solids that give
/// way, on the table's own example of a place as a model.
@Suite struct DioramaModelTests {
    private let page = CGSize(width: 430, height: 932)

    @Test(arguments: [0.0, 0.3, 1]) func theEyeFindsTheSpotUnderAPoint(_ side: Double) throws {
        var eye = Eye(target: GroundSpot(east: 10, north: 20), page: page, top: 110, dock: 190)
        (eye.side, eye.zoom) = (side, 1.4)
        #expect(eye.point(eye.target) == CGPoint(x: eye.clear.midX, y: eye.clear.midY))
        for spot in [GroundSpot(east: -8, north: 41), GroundSpot(east: 24, north: 2)] {
            #expect(try #require(eye.spot(eye.point(spot))).apart(spot) < 1e-6)
        }
        #expect(abs(eye.disc(eye.target).width * 2 - 40 * 1.4) < 1e-9)
        // What stands up rises on the page from the side, and hides nothing behind it from above.
        #expect((eye.point(eye.target, up: 6).y < eye.point(eye.target).y - 1) == (side > 0))
    }

    @Test func fromTheSideItLooksDownAtSixtyDegrees() {
        let eye = Eye(target: GroundSpot(east: 0, north: 0), page: page)
        #expect(abs(eye.pitch - .pi / 3) < 1e-9)
        let disc = eye.disc(eye.target)
        #expect(abs(disc.height / disc.width - 0.87) < 0.01)
    }

    @Test func aFingerCannotDragPastThePlace() {
        let frame = GroundFrame(west: -55, east: 52.5, south: -18, north: 62.5)
        var eye = Eye(target: GroundSpot(east: 500, north: -500), page: page, top: 110, dock: 190)
        eye.keep(inside: frame)
        #expect(eye.target.east > 0 && eye.target.east < frame.east && eye.target.north > frame.south && eye.target.north < 20)
        eye.zoom = eye.farthest(frame)
        for (east, north) in [(frame.west, 20), (frame.east, 20), (0, frame.south)] {
            eye.target = frame.middle
            #expect(eye.clear.insetBy(dx: -40, dy: -40).contains(eye.point(GroundSpot(east: east, north: north))))
        }
    }

    @Test func aCrowdOnOneSpotStepsApartAFootAtMost() {
        let heap = [(0.0, 0.0), (0, 0), (3, 0), (3, 2), (12, 0)].map { GroundSpot(east: $0.0, north: $0.1) }
        let lies = stepApart(heap)
        for (was, now) in zip(heap, lies) { #expect(was.apart(now) < 1.001) }
        #expect(lies[0].apart(lies[1]) > 1)
        #expect(lies[4] == heap[4])
        // Two who stand three feet apart lie whole side by side.
        let pair = stepApart([heap[0], heap[2]])
        #expect(pair[0].apart(pair[1]) > 3.999)
    }

    /// The table's example of a place as a model, with these creatures in it.
    private func yard(_ creatures: [String: (Double, Double)]) throws -> Diorama {
        let told = try Goldens.lines("model-tape.jsonl")
        let sent = try JSONDecoder().decode(JSONValue.self, from: #require(told.first))
        func at(_ spot: (Double, Double)) -> JSONValue { .object(["x_ft": .number(spot.0), "y_ft": .number(spot.1), "z_ft": .number(0)]) }
        let positions = JSONValue.object(["me": at((0, 20)), "creatures": .object(creatures.mapValues(at)), "anchors": .array([])])
        var event = try #require(sent["event"]?.object)
        event["positions"] = positions
        var line = try #require(sent.object)
        line["event"] = .object(event)
        let hello = #"{"message":{"type":"hello","wire":1,"hash":"\#(Wire.hash)","run":"r","language":"en","handle":"bren","title":""}}"#
        // The place shows once the table asks.
        let lines = try [Data(hello.utf8), JSONEncoder().encode(JSONValue.object(line)), #require(told.last)]
        let tape = lines.reduce(into: Data()) { $0 += $1 + [10] }
        let view = try Tape.read(tape).map(Action.init).reduce(PageView()) { $0.reduce($1) }
        return try #require(view.diorama())
    }

    @Test func thePlaceComesWithItsModelAndItsHour() throws {
        let diorama = try yard([:])
        #expect(diorama.hour == .evening)
        #expect(diorama.model?.solids.count == 4)
        #expect(diorama.frame == GroundFrame(west: -55, east: 52.5, south: -18, north: 62.5))
        #expect(diorama.you?.stands == GroundSpot(east: 0, north: 20))
    }

    /// The example's solids by their place in it: the house, a hedge, the woodpile, a gate's leaf.
    @Test func whatStandsBeforeAPersonGivesWay() throws {
        func gives(_ at: (Double, Double), side: Double = 1) throws -> [Int: Diorama.Gives] {
            let diorama = try yard(["goblin_1": at])
            var eye = Eye(target: GroundSpot(east: at.0, north: at.1), page: page)
            eye.side = side
            return diorama.gives(from: eye)
        }
        #expect(try gives((-10, 30)).isEmpty)
        #expect(try gives((-25, 38.5)) == [2: .body])
        #expect(try gives((-25, 31)).isEmpty)
        // Just inside the long wall it is the wall, deeper in the roof, between them both; from above only the roof.
        #expect(try gives((-10, 47)) == [0: .body])
        #expect(try gives((-10, 53)) == [0: .roof])
        #expect(try gives((-10, 50)) == [0: [.body, .roof]])
        #expect(try gives((-10, 53), side: 0) == [0: .roof])
        #expect(try gives((-50, -7.5)) == [1: .body])
    }
}
