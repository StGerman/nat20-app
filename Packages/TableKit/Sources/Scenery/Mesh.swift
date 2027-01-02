import Foundation

/// A point in feet: east, up and south, as the eye's matrix takes them (north is away from it).
struct Point: Equatable {
    var east: Float
    var up: Float
    var south: Float

    init(_ east: Double, _ north: Double, _ up: Double = 0) { (self.east, self.up, self.south) = (Float(east), Float(up), Float(-north)) }

    private init(_ east: Float, _ up: Float, _ south: Float) { (self.east, self.up, self.south) = (east, up, south) }

    static func - (one: Point, two: Point) -> Point { Point(one.east - two.east, one.up - two.up, one.south - two.south) }

    var long: Float { (east * east + up * up + south * south).squareRoot() }

    func cross(_ other: Point) -> Point {
        Point(up * other.south - south * other.up, south * other.east - east * other.south, east * other.up - up * other.east)
    }
}

/// How the shade under things falls on a surface.
enum Shade: Float {
    case none = 0
    /// The ground: darker right under a wall, from the place's own shade sheet.
    case ground = 1
    /// What stands: darker at its foot.
    case foot = 2
}

/// A run of triangles that share a picture and a way of drawing.
struct Piece: Equatable {
    enum Mode: Equatable {
        case solid
        /// Its clear parts are cut away.
        case cut
        /// Laid over what is there, letting through what its picture lets through.
        case strip
        case grass
        case mist
    }

    /// Whose piece it is, when it can give way before a person.
    struct Owner: Hashable {
        let solid: Int
        let roof: Bool
    }

    let picture: Picture
    let mode: Mode
    let owner: Owner?
    let casts: Bool
    var first: Int
    var count: Int
}

/// A picture the place is drawn with: the table's, by its art path, or one of the app's own.
enum Picture: Hashable {
    case art(String)
    case own(Own)

    enum Own: String, CaseIterable { case meadow, trees, grass, road, creek, sea }
}

/// Everything that is drawn of a place: corners of ten numbers each (a point, the way it faces, where
/// on its picture, its shade, its sway) and the pieces they make.
struct Mesh {
    static let stride = 10
    private(set) var corners: [Float] = []
    private(set) var pieces: [Piece] = []

    /// One corner: where it is and where on the picture, from its lower left.
    typealias Corner = (at: Point, over: (Double, Double))

    /// What the next faces are drawn with.
    struct Brush {
        var picture: Picture
        var mode = Piece.Mode.solid
        var owner: Piece.Owner?
        var casts = true
        var shade = Shade.foot
        /// How far its top goes with the wind, in feet.
        var sway = 0.0
        /// The picture is taken from a new spot every few feet, so that no repeat is seen.
        var loose = false
        /// What is flat in itself, and does not rise and fall with the eye.
        var flat = false
        /// On flat ground: the picture's top is to the east, not to the north.
        var turned = false
    }

    /// A flat face, cut into triangles from its first corner.
    mutating func face(_ corners: [Corner], _ brush: Brush, facing: Point? = nil) {
        guard corners.count > 2 else { return }
        let normal = facing ?? (corners[1].at - corners[0].at).cross(corners[2].at - corners[0].at)
        let long = max(normal.long, 1e-6)
        let flags = (brush.shade.rawValue + (brush.loose ? 4 : 0), (brush.flat ? 0 : 1) + Float(min(brush.sway, 0.99)))
        let start = self.corners.count / Self.stride
        for index in 1..<corners.count - 1 {
            for corner in [corners[0], corners[index], corners[index + 1]] {
                self.corners += [corner.at.east, corner.at.up, corner.at.south]
                self.corners += [normal.east / long, normal.up / long, normal.south / long]
                self.corners += [Float(corner.over.0), Float(corner.over.1), flags.0, flags.1]
            }
        }
        add(brush, from: start)
    }

    private mutating func add(_ brush: Brush, from start: Int) {
        let piece = Piece(
            picture: brush.picture, mode: brush.mode, owner: brush.owner, casts: brush.casts, first: start,
            count: corners.count / Self.stride - start)
        if let last = pieces.last, last.goesOn(with: piece) {
            pieces[pieces.count - 1].count += piece.count
        } else {
            pieces.append(piece)
        }
    }
}

extension Piece {
    /// Whether the other begins where this one ends and is drawn in the same way.
    fileprivate func goesOn(with next: Piece) -> Bool {
        var same = next
        (same.first, same.count) = (first, count)
        return same == self && first + count == next.first
    }
}
