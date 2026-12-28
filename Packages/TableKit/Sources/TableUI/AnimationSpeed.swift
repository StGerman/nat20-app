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

    /// The same as a motion that slows to its end; `still` is Reduce Motion.
    func motion(_ seconds: Double, still: Bool) -> Animation? {
        still ? nil : time(seconds).map { .easeOut(duration: $0) }
    }
}

extension EnvironmentValues {
    @Entry public var animationSpeed = AnimationSpeed.usual
}
