import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// A spot on the ground of a place, in the engine's feet.
public struct GroundSpot: Equatable, Sendable, Encodable {
    public var east: Double
    public var north: Double

    public init(east: Double, north: Double) { (self.east, self.north) = (east, north) }

    func apart(_ other: GroundSpot) -> Double { hypot(east - other.east, north - other.north) }
}

/// From where the page looks at a place ("Who's where", docs/who-is-where-design.md §3): north up, always;
/// from the side at 60 degrees or straight from above, and anything between while it moves. What is
/// drawn, the tokens laid over it and the rules tested without a picture all use this one.
public struct Eye: Equatable, Sendable {
    /// The spot in the middle of the page between its bars.
    public var target: GroundSpot
    /// 1 draws a token 40 points wide there.
    public var zoom = 1.0
    /// 1 from the side, 0 from above.
    public var side = 1.0
    /// The page, edge to edge, and how much of it lies under the bar at the top and the dock.
    public var page: CGSize
    public var top = 0.0
    public var dock = 0.0

    public init(target: GroundSpot, page: CGSize, top: Double = 0, dock: Double = 0) {
        (self.target, self.page, self.top, self.dock) = (target, page, top, dock)
    }

    /// How far down it looks from the side, in radians: 60 degrees (Stas, 2027-01-01).
    static let tilt = Double.pi / 3
    public static let closest = 3.0

    /// Points a foot takes at the target.
    public var scale: Double { 40 / (2 * Diorama.reach) * zoom }
    /// Slow at both ends (design decision 62).
    private var eased: Double { side < 0.5 ? 4 * side * side * side : 1 - pow(-2 * side + 2, 3) / 2 }
    public var pitch: Double { .pi / 2 + (Self.tilt - .pi / 2) * eased }
    /// How wide the page's height is to the eye: next to nothing from above, so that walls stand flat there.
    var angle: Double { (2.2 + 37.8 * eased) * .pi / 180 }
    public var distance: Double { Double(page.height) / 2 / scale / tan(angle / 2) }
    /// The part of the page no bar lies on.
    public var clear: CGRect { CGRect(x: 0, y: top, width: page.width, height: max(1, page.height - top - dock)) }

    /// Where the eye is: feet east, north and up.
    public var place: (east: Double, north: Double, up: Double) {
        (target.east, target.north - cos(pitch) * distance, sin(pitch) * distance)
    }

    /// The page's point of a spot, so many feet up.
    public func point(_ spot: GroundSpot, up: Double = 0) -> CGPoint {
        let (east, north) = (spot.east - target.east, spot.north - target.north)
        let depth = distance + north * cos(pitch) - up * sin(pitch)
        let grow = distance * scale / max(depth, 1)
        return CGPoint(x: clear.midX + east * grow, y: clear.midY - (north * sin(pitch) + up * cos(pitch)) * grow)
    }

    /// The spot of the ground under a point of the page; nil above the horizon.
    public func spot(_ point: CGPoint) -> GroundSpot? {
        let (right, above) = ((point.x - clear.midX) / scale, (clear.midY - point.y) / scale)
        // The ray through the point: so much down for every `distance` forward.
        let fall = distance * sin(pitch) - above * cos(pitch)
        guard fall > 0.001 else { return nil }
        let steps = distance * sin(pitch) / fall
        let forward = distance * cos(pitch) + above * sin(pitch)
        return GroundSpot(east: target.east + right * steps, north: target.north - cos(pitch) * distance + forward * steps)
    }

    /// The disc of a token on the page: its middle, and half its width and height.
    public func disc(_ at: GroundSpot) -> Oval {
        let middle = point(at)
        let east = point(GroundSpot(east: at.east + Diorama.reach, north: at.north))
        let north = point(GroundSpot(east: at.east, north: at.north + Diorama.reach))
        let south = point(GroundSpot(east: at.east, north: at.north - Diorama.reach))
        return Oval(x: middle.x, y: (north.y + south.y) / 2, width: east.x - middle.x, height: (south.y - north.y) / 2)
    }

    /// Keeps the target inside the place, so that a finger cannot drag past it.
    public mutating func keep(inside frame: GroundFrame) {
        let (wide, deep) = (clear.width / 2 / scale, clear.height / 2 / scale / sin(pitch))
        // A hand's breadth past the edge, for the token that stands on it; the whole place in view stays put.
        func kept(_ at: Double, _ low: Double, _ high: Double) -> Double {
            guard low < high else { return (low + high) / 2 }
            let past = min(2 * Diorama.reach, high - low)
            return min(max(at, low - past), high + past)
        }
        target.east = kept(target.east, frame.west + wide, frame.east - wide)
        target.north = kept(target.north, frame.south + deep, frame.north - deep)
    }

    /// The zoom at which the whole place is between the bars.
    public func farthest(_ frame: GroundFrame) -> Double {
        let feet = max((frame.east - frame.west) / clear.width, (frame.north - frame.south) * sin(pitch) / clear.height)
        return min(1, 2 * Diorama.reach / 40 / feet)
    }
}

/// A token's disc on the page.
public struct Oval: Sendable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    func inside(_ rect: CGRect) -> Bool {
        x - width >= rect.minX && x + width <= rect.maxX && y - height >= rect.minY && y + height <= rect.maxY
    }

    func touches(_ rect: CGRect) -> Bool {
        let (near, level) = (min(max(x, rect.minX), rect.maxX) - x, min(max(y, rect.minY), rect.maxY) - y)
        return (near / width) * (near / width) + (level / height) * (level / height) < 1
    }
}

/// The ground a place covers, in the engine's feet.
public struct GroundFrame: Equatable, Sendable, Encodable {
    public var west: Double
    public var east: Double
    public var south: Double
    public var north: Double
}
