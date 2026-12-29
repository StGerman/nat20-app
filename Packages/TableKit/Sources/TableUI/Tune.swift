import Foundation
import Screen

/// The double bass (design §8.2, decision 64): where the party is, by day or by night, and the last word of the
/// arrivals book. It never says how a thing came out.
public enum Tune: String, CaseIterable, Sendable {
    case day = "theme-day"
    case night = "theme-night"
    /// One low note.
    case end = "theme-end"

    /// The theme of a new place's row. The evening is day, and so is a table that does not say.
    init(opening line: StoryLine) {
        self = line.daylight == "night" ? .night : .day
    }
}

extension Sounds {
    /// The volume of the bass, from 0 to 100.
    public nonisolated static let music = "sound.music"

    /// The bass begins in so many seconds, in place of what it was playing. While another app plays, it steps aside.
    public func tune(_ what: Tune, after wait: Double = 0) {
        if !out.othersPlay() { bass(what, after: wait) }
    }

    /// The low note in Settings: the player asks to hear it, whatever else plays.
    public func sampleTune() { bass(.end, after: 0) }

    /// The bass goes out in a third of a second.
    public func fadeTune() {
        told("fade")
        out.fade()
    }

    /// Its takes go round as the things' do, but every one is played as it was recorded: they are tuned.
    private func bass(_ what: Tune, after wait: Double) {
        let volume = volume(Self.music)
        guard volume > 0, let (take, _) = next(what.rawValue) else { return }
        out.play(Playing(take: take, part: .bass, waits: wait, gain: volume))
    }
}
