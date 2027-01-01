import Screen
import SwiftUI

/// Everything of the page that slides: from where it looks and where everybody lies. A token that has just come
/// or gone has nowhere to slide from, so a difference holds only those who are on both sides.
struct PlaceLook: VectorArithmetic {
    /// East, north, zoom and side.
    var eye: SIMD4<Double> = .zero
    /// The room the bars take, at the top and at the dock.
    var bars: SIMD2<Double> = .zero
    var people: [String: SIMD2<Double>] = [:]
    /// Where things are, and not how far they have to go.
    private var places = false

    static let zero = PlaceLook()

    private init() {}

    init(_ eye: Eye, _ tokens: [Diorama.Token]) {
        self.eye = [eye.target.east, eye.target.north, eye.zoom, eye.side]
        bars = [eye.top, eye.dock]
        people = Dictionary(tokens.map { ($0.handle, [$0.lies.east, $0.lies.north]) }) { first, _ in first }
        places = true
    }

    /// Puts the eye and the tokens where this says they are.
    func set(_ eye: inout Eye, _ tokens: inout [Diorama.Token]) {
        eye.target = GroundSpot(east: self.eye.x, north: self.eye.y)
        (eye.zoom, eye.side) = (self.eye.z, self.eye.w)
        (eye.top, eye.dock) = (bars.x, bars.y)
        for at in tokens.indices {
            if let spot = people[tokens[at].handle] { tokens[at].lies = GroundSpot(east: spot.x, north: spot.y) }
        }
    }

    static func + (one: PlaceLook, two: PlaceLook) -> PlaceLook { one.with(two, 1) }
    static func - (one: PlaceLook, two: PlaceLook) -> PlaceLook { one.with(two, -1) }

    private func with(_ other: PlaceLook, _ sign: Double) -> PlaceLook {
        var out = self
        out.eye += other.eye * sign
        out.bars += other.bars * sign
        for (handle, spot) in other.people {
            if let mine = people[handle] { out.people[handle] = mine + spot * sign } else if !places { out.people[handle] = spot * sign }
        }
        // Between two places the way is only for those in both.
        if places, other.places {
            out.people = out.people.filter { other.people[$0.key] != nil }
            out.places = false
        } else {
            out.places = places || other.places
        }
        return out
    }

    mutating func scale(by factor: Double) {
        eye *= factor
        bars *= factor
        people = people.mapValues { $0 * factor }
    }

    var magnitudeSquared: Double {
        (eye * eye).sum() + (bars * bars).sum() + people.values.reduce(0) { $0 + ($1 * $1).sum() }
    }
}
