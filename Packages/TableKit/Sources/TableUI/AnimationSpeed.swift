import SwiftUI

/// How fast the app's own motion runs (design §8.1, decision 62). The times in the design are those of
/// `medium`, and the app is set to `fast`. The time a thing stands to be read is not motion and stays.
public enum AnimationSpeed: String, CaseIterable, Sendable {
    case slow, medium, fast
    /// Nothing moves, as under Reduce Motion.
    case atOnce

    public static let usual = AnimationSpeed.fast

    /// How long a motion of `seconds` in the design takes; nil when nothing moves.
    func time(_ seconds: Double) -> Double? {
        switch self {
        case .slow: seconds * 2
        case .medium: seconds
        case .fast: seconds / 2
        case .atOnce: nil
        }
    }

    /// The field's spring (decision 52). As it was built and accepted it is the `fast` one.
    var fieldSpring: Animation? { time(0.66).map { .spring(response: $0, dampingFraction: 0.9) } }

    /// The same as a motion that slows to its end; `still` is Reduce Motion.
    func motion(_ seconds: Double, still: Bool) -> Animation? {
        still ? nil : time(seconds).map { .easeOut(duration: $0) }
    }
}

extension EnvironmentValues {
    @Entry public var animationSpeed = AnimationSpeed.usual
    /// "End turn" lights up when the dock has nothing left to offer; the player may turn it off (decision 60).
    @Entry public var lightsEndTurn = true
    /// The developer's switch: the die's tile comes up in place instead of tearing off the dock (decision 61).
    @Entry public var dieInPlace = false
    /// A UI test's: what stands a moment to be read stands until a finger ends it, however slow the machine looks.
    @Entry public var momentsHold = false
}
