import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// What a hand does to the view ("Who's where", docs/who-is-where-design.md §3): a finger moves over the place,
/// two go closer or farther, and neither leaves the place.
extension Eye {
    /// The ground that was under the finger is under it still.
    public func dragged(from: CGPoint, to: CGPoint, inside frame: GroundFrame) -> Eye {
        guard let was = spot(from), let now = spot(to) else { return self }
        var eye = self
        eye.target.east += was.east - now.east
        eye.target.north += was.north - now.north
        eye.keep(inside: frame)
        return eye
    }

    /// Closer or farther, never past the whole place or three times a token's usual size; the ground between
    /// the fingers stays there.
    public func pinched(by grows: Double, around middle: CGPoint, inside frame: GroundFrame) -> Eye {
        var eye = self
        eye.zoom = min(max(zoom * grows, farthest(frame)), Self.closest)
        guard let was = spot(middle), let now = eye.spot(middle) else { return eye }
        eye.target.east += was.east - now.east
        eye.target.north += was.north - now.north
        eye.keep(inside: frame)
        return eye
    }

    /// Whether there is more of the place to see for a finger that goes `right` points across; where there is
    /// none, the swipe turns the table's page.
    public func moves(_ right: Double, inside frame: GroundFrame) -> Bool {
        let from = CGPoint(x: clear.midX, y: clear.midY)
        let to = CGPoint(x: from.x + (right < 0 ? -8 : 8), y: from.y)
        return abs(dragged(from: from, to: to, inside: frame).target.east - target.east) > 0.01
    }

    /// The view that has this spot in the middle.
    public func looking(at spot: GroundSpot, inside frame: GroundFrame) -> Eye {
        var eye = self
        eye.target = spot
        eye.keep(inside: frame)
        return eye
    }
}
