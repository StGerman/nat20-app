import Foundation
import Seat

/// The place never hides a person (docs/who-is-where-design.md, rule W2): what stands between the eye and
/// a token gives way, a house's roof apart from its walls.
extension Diorama {
    /// What of a solid gives way.
    public struct Gives: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        public static let roof = Gives(rawValue: 1)
        /// The walls of a house, and the whole of anything else.
        public static let body = Gives(rawValue: 2)
    }

    /// What gives way to this eye, by the solid's index in the model.
    public func gives(from eye: Eye) -> [Int: Gives] {
        let from = eye.place
        let rays = tokens.flatMap(\.lies.rim).map { Ray(foot: $0, eye: from) }
        var out: [Int: Gives] = [:]
        for (index, solid) in (model?.solids ?? []).enumerated() {
            let parts = solid.parts
            let gives = parts.reduce(into: Gives()) { gives, part in
                if !gives.contains(part.gives), rays.contains(where: part.stops) { gives.insert(part.gives) }
            }
            if !gives.isEmpty { out[index] = gives }
        }
        return out
    }
}

extension GroundSpot {
    /// The middle of the token that lies here and eight points of its rim.
    fileprivate var rim: [GroundSpot] {
        [self]
            + (0..<8).map { turn in
                let angle = Double(turn) * .pi / 4
                return GroundSpot(east: east + cos(angle) * Diorama.reach, north: north + sin(angle) * Diorama.reach)
            }
    }
}

/// From a point of a token up to the eye: so many feet east and north for each foot up.
private struct Ray {
    let foot: GroundSpot
    let east: Double
    let north: Double

    init(foot: GroundSpot, eye: (east: Double, north: Double, up: Double)) {
        self.foot = foot
        (east, north) = ((eye.east - foot.east) / eye.up, (eye.north - foot.north) / eye.up)
    }

    func at(_ up: Double) -> GroundSpot { GroundSpot(east: foot.east + east * up, north: foot.north + north * up) }
}

/// A corner of a solid: over which spot, and how high.
private typealias Corner = (at: GroundSpot, up: Double)

/// A flat piece of a solid: a face through three corners that a ray may go through.
private struct Part {
    let gives: Diorama.Gives
    let corners: [Corner]

    /// Whether a ray goes through the face: it is cut into triangles from its first corner.
    func stops(_ ray: Ray) -> Bool {
        (1..<corners.count - 1).contains { crosses(ray, corners[0], corners[$0], corners[$0 + 1]) }
    }

    /// Seen along the ray everything lies on the ground; there the foot must be inside the triangle, and the
    /// face above it.
    private func crosses(_ ray: Ray, _ one: Corner, _ two: Corner, _ three: Corner) -> Bool {
        func seen(_ corner: Corner) -> (x: Double, y: Double) {
            (corner.at.east - ray.east * corner.up - ray.foot.east, corner.at.north - ray.north * corner.up - ray.foot.north)
        }
        let (first, second, third) = (seen(one), seen(two), seen(three))
        let parts = [(second, third), (third, first), (first, second)].map { $0.0.x * $0.1.y - $0.0.y * $0.1.x }
        let whole = parts.reduce(0, +)
        guard abs(whole) > 1e-9, parts.allSatisfy({ $0 / whole >= 0 }) else { return false }
        return (parts[0] * one.up + parts[1] * two.up + parts[2] * three.up) / whole > 0.01
    }
}

extension Wire.SeatSolid {
    /// Its faces, as far as they can stand before somebody.
    fileprivate var parts: [Part] {
        switch self {
        case .house(let house): house.parts
        case .line(let line):
            zip(line.pointsFt, line.pointsFt.dropFirst()).flatMap { slab($0, $1, thick: line.thickFt, from: 0, to: line.heightFt) }
        case .box(let box): prism(box.footprintFt.map(GroundSpot.init), from: 0, to: box.heightFt)
        case .board(let board): slab(board.fromFt, board.toFt, thick: board.thickFt, from: board.baseFt, to: board.baseFt + board.heightFt)
        case .unknown: []
        }
    }

    /// An upright slab along a line, half its thickness to each side.
    private func slab(_ from: [Double], _ to: [Double], thick: Double, from low: Double, to high: Double) -> [Part] {
        let (one, two) = (GroundSpot(from), GroundSpot(to))
        let long = max(one.apart(two), 0.001)
        let (east, north) = (-(two.north - one.north) / long * thick / 2, (two.east - one.east) / long * thick / 2)
        guard thick > 0 else { return [wall(one, two, low, high)] }
        func beside(_ at: GroundSpot, _ by: Double) -> GroundSpot { GroundSpot(east: at.east + east * by, north: at.north + north * by) }
        return prism([beside(one, -1), beside(two, -1), beside(two, 1), beside(one, 1)], from: low, to: high)
    }

    private func prism(_ outline: [GroundSpot], from low: Double, to high: Double) -> [Part] {
        guard outline.count > 2 else { return [] }
        return zip(outline, outline.dropFirst() + outline.prefix(1)).map { wall($0, $1, low, high) }
            + [Part(gives: .body, corners: outline.map { ($0, high) })]
    }
}

private func wall(_ one: GroundSpot, _ two: GroundSpot, _ low: Double, _ high: Double) -> Part {
    Part(gives: .body, corners: [(one, low), (two, low), (two, high), (one, high)])
}

extension Wire.SeatSolid.HouseBody {
    /// Four walls, two of them under a gable, and the two slopes of the roof.
    fileprivate var parts: [Part] {
        let at = footprintFt.map(GroundSpot.init)
        guard at.count == 4 else { return [] }
        let (first, second) = (at[0].half(to: at[3]), at[1].half(to: at[2]))
        return [
            wall(at[0], at[1], 0, wallFt), wall(at[2], at[3], 0, wallFt),
            Part(gives: .body, corners: [(at[1], 0), (at[2], 0), (at[2], wallFt), (second, ridgeFt), (at[1], wallFt)]),
            Part(gives: .body, corners: [(at[3], 0), (at[0], 0), (at[0], wallFt), (first, ridgeFt), (at[3], wallFt)]),
            Part(gives: .roof, corners: [(at[0], wallFt), (at[1], wallFt), (second, ridgeFt), (first, ridgeFt)]),
            Part(gives: .roof, corners: [(at[2], wallFt), (at[3], wallFt), (first, ridgeFt), (second, ridgeFt)]),
        ]
    }
}

extension GroundSpot {
    /// From the wire's `[east, north]`.
    fileprivate init(_ pair: [Double]) { self.init(east: pair.first ?? 0, north: pair.count > 1 ? pair[1] : 0) }

    fileprivate func half(to other: GroundSpot) -> GroundSpot {
        GroundSpot(east: (east + other.east) / 2, north: (north + other.north) / 2)
    }
}
