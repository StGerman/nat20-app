import Foundation

/// What a thing tells at the table (design §8.2, decision 63), the lightest first. Everything else is silent.
public enum Sound: Int, CaseIterable, Sendable {
    /// The turn has come to the player: a knock on the table.
    case turn
    /// A sheet of paper turns to a new chapter.
    case page
    /// The hero's own die rolls over wood.
    case die
    /// The hero got Hit Points back.
    case healed
    /// The hero's own roll did not work, or worked.
    case missed, worked
    /// The hero lost Hit Points.
    case hurt
    /// A pen stroke, and the arrivals book shuts.
    case signed

    /// How the hero's own roll came out, as the table ruled it. Damage and initiative have no such word.
    init?(outcome: String) {
        switch outcome {
        case "hit", "critical_hit", "success": self = .worked
        case "miss", "failure": self = .missed
        default: return nil
        }
    }

    /// The sounds the player chooses from, by the name of their files, the one Stas picked first; or the only one.
    public var choices: [String] {
        switch self {
        case .turn: ["turn-knock", "turn-dice", "turn-ink"]
        case .worked: ["win-steel", "win-mugs", "win-coin"]
        case .healed: ["heal-breath", "heal-vials", "heal-sip"]
        case .page: ["page"]
        case .die: ["die"]
        case .missed: ["miss"]
        case .hurt: ["hurt"]
        case .signed: ["sign"]
        }
    }

    /// Where the player's choice is kept.
    public var key: String { "sound.\(choices[0].prefix { $0 != "-" })" }

    /// It tells how a die came out, and is one sound with it.
    fileprivate var tellsADie: Bool { self == .worked || self == .missed }
}

/// The takes of every sound, as they lie in a build. A build without the files has none, and is silent.
public struct SoundShelf: Equatable, Sendable {
    public struct Take: Equatable, Sendable {
        public let file: URL
        /// Where in the file the thing lands: the die's last knock, the book's shutting. Zero at its start.
        public let lands: Double

        public init(file: URL, lands: Double = 0) {
            (self.file, self.lands) = (file, lands)
        }
    }

    /// By the sound's name, in the order of their numbers.
    public let takes: [String: [Take]]

    public init(takes: [String: [Take]] = [:]) {
        self.takes = takes
    }

    /// The folder the build copied in: `turn-knock-1.wav`, `turn-knock-2.wav` and so on, and `lands.json`, seconds by file.
    public init(folder: URL?) {
        let names = folder.flatMap { try? FileManager.default.contentsOfDirectory(atPath: $0.path) } ?? []
        var (takes, lands) = ([String: [(number: Int, take: Take)]](), [String: Double]())
        if let folder {
            let said = try? Data(contentsOf: folder.appending(path: "lands.json"))
            lands = said.flatMap { try? JSONDecoder().decode([String: Double].self, from: $0) } ?? [:]
            for name in names where name.hasSuffix(".wav") {
                let parts = name.dropLast(4).split(separator: "-")
                guard let number = parts.last.flatMap({ Int($0) }) else { continue }
                let take = Take(file: folder.appending(path: name), lands: lands[name] ?? 0)
                takes[parts.dropLast().joined(separator: "-"), default: []].append((number, take))
            }
        }
        self.init(takes: takes.mapValues { $0.sorted { $0.number < $1.number }.map(\.take) })
    }
}

/// One playing of a take: from where in it, after how long, and how it differs from the time before.
public struct Playing: Equatable, Sendable {
    /// Who plays it. The bass plays one tune at a time.
    public enum Part: Sendable { case things, bass, pen }

    public let take: SoundShelf.Take
    public var part = Part.things
    /// Seconds of the file left out, so that it lands in time.
    public var skips = 0.0
    /// Seconds of silence before it, at the file's own rate.
    public var waits = 0.0
    /// How much faster it runs, and so how much higher it is: 1 is as recorded.
    public var rate = 1.0
    /// How loud, from 0 to 1, the player's volume in it.
    public var gain = 1.0
}

/// What plays them: the phone's speaker, or a test's list.
@MainActor public struct SoundOut {
    let play: @MainActor (Playing) -> Void
    /// What sounds of the things goes out at once.
    let hush: @MainActor () -> Void
    /// The bass goes out, not at once.
    let fade: @MainActor () -> Void
    /// The player listens to something of their own.
    let othersPlay: @MainActor () -> Bool

    public init(
        play: @escaping @MainActor (Playing) -> Void, hush: @escaping @MainActor () -> Void,
        fade: @escaping @MainActor () -> Void, othersPlay: @escaping @MainActor () -> Bool
    ) {
        (self.play, self.hush, self.fade, self.othersPlay) = (play, hush, fade, othersPlay)
    }
}

/// The things on the table (design §8.2): which take plays, how loud, and that two at once are one.
@MainActor public final class Sounds {
    /// The volume of the things, from 0 to 100. The bass and the pen have their own (`music`).
    public nonisolated static let effects = "sound.effects"
    public nonisolated static let usualVolume = 70.0
    /// Two within this many seconds are one, the heavier.
    private static let together = 0.5

    let saved: UserDefaults
    private let shelf: SoundShelf
    let out: SoundOut
    private let clock: () -> Date
    /// Told of every sound asked for, heard or not, and of the bass going out: a simulator has no ear.
    let told: (String) -> Void
    private var last: (what: Sound, lands: Date)?
    /// How many times each sound has played, by its name.
    private var played: [String: Int] = [:]

    public init(
        saved: UserDefaults = .standard, shelf: SoundShelf, out: SoundOut, clock: @escaping () -> Date = { .now },
        told: @escaping (String) -> Void = { _ in }
    ) {
        (self.saved, self.shelf, self.out, self.clock, self.told) = (saved, shelf, out, clock, told)
    }

    /// A thing sounds at the table, and lands `lead` seconds from now, as the screen does.
    public func play(_ what: Sound, landsIn lead: Double = 0) {
        let now = clock()
        if let last, now.timeIntervalSince(last.lands) < Self.together {
            let ends = last.what == .die && (what == .die || what.tellsADie)
            guard ends || what.rawValue > last.what.rawValue else { return }
            // The die that has landed rings on under what it came to; one stopped halfway gives way.
            if !ends || now.timeIntervalSince(last.lands) < -0.05 { out.hush() }
        }
        last = (what, now + lead)
        sound(chosen(what), landsIn: lead)
    }

    /// Played in Settings to be heard: over any other, whatever came before.
    public func sample(_ what: Sound) {
        out.hush()
        last = nil
        sound(chosen(what), landsIn: nil)
    }

    /// The player's own choice, or the first where there is none.
    public func chosen(_ what: Sound) -> String {
        guard let kept = saved.string(forKey: what.key), what.choices.contains(kept) else { return what.choices[0] }
        return kept
    }

    /// `lead` nil plays all of the file.
    private func sound(_ name: String, landsIn lead: Double?) {
        let volume = volume(Self.effects)
        guard volume > 0, let (take, count) = next(name) else { return }
        var playing = varied(take, count, volume)
        if let lead, take.lands > 0 {
            // In seconds of the file, which run at the playing's own rate, the silence before it too.
            let lead = lead * playing.rate
            (playing.skips, playing.waits) = (max(0, take.lands - max(lead, Self.breath)), max(0, lead - take.lands))
        }
        out.play(playing)
    }

    /// Each round of the takes is a little off the last: no die is thrown for it (Rule 4).
    func varied(_ take: SoundShelf.Take, _ count: Int, _ volume: Double) -> Playing {
        let rate = 1 + 0.04 * (Self.drift(count, by: 0.618) - 0.5)
        return Playing(take: take, rate: rate, gain: volume * (1 - 0.16 * Self.drift(count, by: 0.414)))
    }

    /// How loud the player set it, from 0 to 1, as the ear hears a slider.
    func volume(_ key: String) -> Double {
        pow((saved.object(forKey: key) as? Double ?? Self.usualVolume) / 100, 1.6)
    }

    /// The take to play now, and how many came before it: they go round. Nil in a build without the files.
    func next(_ name: String) -> (take: SoundShelf.Take, count: Int)? {
        told(name)
        guard let takes = shelf.takes[name], !takes.isEmpty else { return nil }
        let count = played[name, default: 0]
        played[name] = count + 1
        return (takes[count % takes.count], count)
    }

    /// How much of a landing is heard before it, at the least.
    private static let breath = 0.02

    /// From 0 to 1, never near where it was the time before.
    private static func drift(_ count: Int, by step: Double) -> Double { (Double(count) * step).truncatingRemainder(dividingBy: 1) }
}
