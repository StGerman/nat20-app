import Scenery
import Screen
import Seat
import SwiftUI

/// The picture of the place with what gives way to the people: a roof, a wall or a pile fades out of their way
/// and back (rule W2), and the grass moves while `breeze` runs.
struct PlaceGround: View, Animatable {
    let painter: Painter
    let eye: Eye
    let hour: Wire.SeatHour
    let darkTheme: Bool
    var gone: Gone
    var breeze: Double

    nonisolated var animatableData: AnimatablePair<Gone, Double> {
        get { AnimatablePair(gone, breeze) }
        set { (gone, breeze) = (newValue.first, newValue.second) }
    }

    var body: some View {
        PlaceCanvas(
            painter: painter,
            moment: Moment(eye: eye, hour: hour, darkTheme: darkTheme, stays: gone.stays, wind: (Float(breeze), 1))
        )
        .accessibilityHidden(true)
    }
}

/// How far each solid has given way, by its index: a roof (x) goes whole, the rest (y) to a shadow of itself.
/// One that is not named stands whole.
struct Gone: VectorArithmetic {
    var parts: [Int: SIMD2<Double>] = [:]

    /// What is left of a wall, a pile or a fence somebody is behind.
    static let left = 0.22
    static let zero = Gone()

    init(_ gives: [Int: Diorama.Gives] = [:]) {
        parts = gives.mapValues { [$0.contains(.roof) ? 1 : 0, $0.contains(.body) ? 1 - Self.left : 0] }
    }

    var stays: [Int: Moment.Stays] {
        parts.filter { $0.value.x > 0.001 || $0.value.y > 0.001 }
            .mapValues { Moment.Stays(roof: Float(max(0, 1 - $0.x)), body: Float(max(0, 1 - $0.y))) }
    }

    static func + (one: Gone, two: Gone) -> Gone {
        var sum = one
        sum.parts.merge(two.parts) { $0 + $1 }
        return sum
    }

    static func - (one: Gone, two: Gone) -> Gone {
        var less = two
        less.scale(by: -1)
        return one + less
    }

    mutating func scale(by factor: Double) { parts = parts.mapValues { $0 * factor } }

    var magnitudeSquared: Double { parts.values.reduce(0) { $0 + ($1 * $1).sum() } }
}
