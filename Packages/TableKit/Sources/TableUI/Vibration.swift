import Foundation

/// The five moments the hand feels (design §8.1, decision 59), the lightest first. Everything else is silent.
public enum Vibration: Int, Sendable {
    /// A question opened for the player.
    case question
    /// The player's own die stopped.
    case die
    /// The hero lost Hit Points.
    case wound
    /// The arrivals book is signed.
    case signed
    /// The Mac's code is read.
    case code
}

/// What the hand was last asked to feel. Two within half a second are one, the heavier: a wound told last and
/// the question after it come together.
public struct Felt: Equatable, Sendable {
    public private(set) var what: Vibration?
    private var at = Date.distantPast
    /// Two of a kind, one after the other, are two.
    private var count = 0

    mutating func feel(_ next: Vibration, at now: Date) {
        if let what, now.timeIntervalSince(at) < 0.5, next.rawValue <= what.rawValue { return }
        (what, at, count) = (next, now, count + 1)
    }
}
