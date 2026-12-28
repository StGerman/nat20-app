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
/// the question after it come together. The table never tells a wound over an open question, so a heavier one
/// after a lighter does not wait for this, nor hold the die back from the frame it stops on.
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

/// The hand that holds the phone: one switch in Settings for all five, on until the player turns it off.
@MainActor public struct Hand {
    /// Older than the four new moments, so that a choice saved for "your turn" alone holds for all five.
    public nonisolated static let key = "vibrate"
    private let saved: UserDefaults
    private let play: @MainActor (Vibration) -> Void

    public init(saved: UserDefaults = .standard, play: @escaping @MainActor (Vibration) -> Void) {
        (self.saved, self.play) = (saved, play)
    }

    public var on: Bool { saved.object(forKey: Self.key) == nil || saved.bool(forKey: Self.key) }

    public func feel(_ what: Vibration) {
        if on { play(what) }
    }
}
