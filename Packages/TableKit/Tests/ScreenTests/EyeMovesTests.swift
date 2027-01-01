import Foundation
import Testing

@testable import Screen

/// What a finger does to the view of a place (docs/who-is-where-design.md §3).
@Suite struct EyeMovesTests {
    private let frame = GroundFrame(west: -60, east: 60, south: -45, north: 45)

    private func eye(side: Double = 1, zoom: Double = 1) -> Eye {
        var eye = Eye(target: GroundSpot(east: 0, north: 0), page: CGSize(width: 430, height: 932), top: 110, dock: 190)
        (eye.side, eye.zoom) = (side, zoom)
        return eye
    }

    @Test(arguments: [0.0, 0.5, 1]) func theGroundStaysUnderTheFinger(_ side: Double) throws {
        let (from, to) = (CGPoint(x: 120, y: 300), CGPoint(x: 180, y: 360))
        let eye = eye(side: side, zoom: 1.5)
        let was = try #require(eye.spot(from)), now = try #require(eye.dragged(from: from, to: to, inside: frame).spot(to))
        #expect(was.apart(now) < 0.001)
    }

    @Test func theGroundStaysBetweenTwoFingers() throws {
        let middle = CGPoint(x: 260, y: 500)
        let closer = eye().pinched(by: 1.7, around: middle, inside: frame)
        #expect(closer.zoom == 1.7)
        #expect(try #require(eye().spot(middle)).apart(#require(closer.spot(middle))) < 0.001)
    }

    @Test func fingersGoNoFartherThanTheWholePlaceAndNoCloserThanThree() {
        #expect(eye().pinched(by: 40, around: .zero, inside: frame).zoom == Eye.closest)
        #expect(eye().pinched(by: 0.001, around: .zero, inside: frame).zoom == eye().farthest(frame))
    }

    /// A swipe moves the place while there is more of it that way, and turns the table's page where there is none.
    @Test func atTheEdgeTheSwipeIsThePages() {
        #expect(eye().moves(30, inside: frame) && eye().moves(-30, inside: frame))
        let west = eye().looking(at: GroundSpot(east: -500, north: 0), inside: frame)
        #expect(!west.moves(30, inside: frame) && west.moves(-30, inside: frame))
        var all = eye()
        all.zoom = all.farthest(frame)
        all.keep(inside: frame)
        #expect(!all.moves(30, inside: frame) && !all.moves(-30, inside: frame))
    }
}
