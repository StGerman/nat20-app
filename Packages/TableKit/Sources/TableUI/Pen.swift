import Foundation
import Screen

/// How fast the story is written out, in words a minute: the player's choice in Settings (decision 46).
public enum TextSpeed: Int, CaseIterable, Sendable {
    case slowest = 120
    case slow = 240
    /// A little faster than most people read, so the pen is never waited for.
    case usual = 360
    case fast = 480
    /// The words show as they come from the table.
    case unlimited = 0
}

/// Writes the story out word by word (design §7.2, decision 46). One row at a time: the next joins the
/// page when the one before it is written, and its first word waits until the page stands where the row
/// can be read. It says what shows and when; the views draw it. Rows with nothing to write land whole.
struct Pen: Equatable {
    enum Stage: Equatable {
        /// Every row on the page is written.
        case still
        /// The last row has its room on the page, and no word yet.
        case awaits
        case writes(until: Date)
    }

    private(set) var stage = Stage.still
    /// The rows written since the player last answered.
    private(set) var inks: [StoryItem.Key: Ink] = [:]
    /// The last row on the page, and where it stands in the story.
    private(set) var last: StoryItem.Key?
    private var place = 0
    private var speed: TextSpeed?

    /// When the row being written is done; nil with none.
    var until: Date? { if case .writes(let until) = stage { until } else { nil } }

    /// The rows on the page, of all that is told.
    func page(_ items: [StoryItem]) -> [StoryItem] {
        guard let last else { return [] }
        return items.lastIndex { $0.id == last }.map { Array(items[...$0]) } ?? items
    }

    /// Something told is not written yet.
    func writes(_ items: [StoryItem]) -> Bool {
        guard let end = items.last else { return false }
        return stage != .still || end.id != last || !end.told
    }

    /// The story as it is told now, at the player's speed; nil lands it whole.
    mutating func take(_ items: [StoryItem], at speed: TextSpeed?, _ now: Date) {
        guard let speed else {
            (stage, inks, last, place) = (.still, [:], items.last?.id, max(0, items.count - 1))
            return
        }
        if speed != self.speed { turn(to: speed, now) }
        var at = find(in: items)
        while true {
            if at >= 0 { follow(items[at], now) }
            if let until, until <= now { stage = .still }
            guard stage == .still, at + 1 < items.count else { break }
            at += 1
            (last, place) = (items[at].id, at)
            guard let script = items[at].script else { continue }
            var ink = Ink(script, at: speed)
            // With no limit nothing waits its turn.
            if speed == .unlimited { ink.write(now) } else { stage = .awaits }
            inks[items[at].id] = ink
        }
        // What the player answered to is read, and is drawn as any other text.
        let unread = Set(items.lazy.filter { $0.script != nil }.map(\.id))
        inks = inks.filter { unread.contains($0.key) }
    }

    /// The player chose another speed: the row being written goes on at it.
    private mutating func turn(to speed: TextSpeed, _ now: Date) {
        self.speed = speed
        guard let last, inks[last] != nil else { return }
        inks[last]?.turn(to: speed, now)
        if speed == .unlimited { inks[last]?.write(now) }
        if stage != .awaits || speed == .unlimited { stage = .writes(until: inks[last]?.end ?? now) }
    }

    /// The page stands where the row can be read: its words come.
    mutating func begin(_ now: Date) {
        guard stage == .awaits, let last else { return }
        inks[last]?.write(now)
        stage = .writes(until: inks[last]?.end ?? now)
    }

    /// The player does not wait: the row being written shows whole.
    mutating func finish(_ now: Date) {
        guard until != nil, let last else { return }
        inks[last]?.finish(now)
        stage = .still
    }

    /// The last row's text may have grown, or become another line.
    private mutating func follow(_ item: StoryItem, _ now: Date) {
        guard let script = item.script, let ink = inks[item.id] else {
            // The player answered: nothing told before that is written out any more.
            if item.script == nil { stage = .still }
            return
        }
        // A line that starts over, and has not come as far as what shows of it, changes nothing yet.
        guard !ink.tells(script), item.told || !Ink(script, at: .unlimited).starts(ink) else { return }
        inks[item.id]?.follow(script)
        guard stage != .awaits else { return }
        inks[item.id]?.write(now)
        stage = .writes(until: inks[item.id]?.end ?? now)
    }

    /// Where the last row stands now. A line still being written has no number of its own: a row told
    /// before it takes the one it had, and it is known by its words.
    private mutating func find(in items: [StoryItem]) -> Int {
        guard let last else { return -1 }
        let same = items.lastIndex { $0.id == last }
        let ink = inks[last]
        let here = { (at: Int) in items[at].script.flatMap { ink?.opens($0) } ?? false }
        let moved = same.map(here) == true ? nil : items.indices.first { $0 >= place && here($0) }
        if let moved {
            inks[last] = nil
            inks[items[moved].id] = ink
            (self.last, place) = (items[moved].id, moved)
            return moved
        }
        if let same {
            place = same
            return same
        }
        // It was taken back.
        stage = .still
        inks[last] = nil
        place = min(place, items.count) - 1
        self.last = place >= 0 ? items[place].id : nil
        defer { place = max(0, place) }
        return place
    }
}

/// A row's words, and when each begins to show.
struct Ink: Equatable {
    /// Each with the space after it.
    private(set) var words: [String]
    /// Of the words the pen has come to, in order; the others do not show.
    private(set) var starts: [Date] = []
    /// When the last of them has had its time.
    private(set) var end = Date.distantPast
    /// Seconds for a word of the average length of time.
    private var pace: Double

    /// How long a word takes to come up out of the paper.
    static let fade = 0.28

    init(_ text: String, at speed: TextSpeed) {
        words = Self.words(text)
        pace = Self.pace(speed)
    }

    private static func pace(_ speed: TextSpeed) -> Double { speed == .unlimited ? 0 : 60 / Double(speed.rawValue) }

    var text: String { words.joined() }
    /// When the last word it has come to shows in full.
    var dry: Date { starts.last.map { $0 + Self.fade } ?? .distantPast }

    /// How much of the word shows, from 0 to 1.
    func light(_ word: Int, at now: Date) -> Double {
        guard starts.indices.contains(word) else { return 0 }
        return min(1, max(0, now.timeIntervalSince(starts[word]) / Self.fade))
    }

    /// The words it has no time for yet follow those it has, none before `now`.
    mutating func write(_ now: Date) {
        for word in words.dropFirst(starts.count) {
            let start = max(end, now)
            starts.append(start)
            end = start + pace * Self.weight(word)
        }
    }

    /// Everything shows, and what is still to come shows as it comes.
    mutating func finish(_ now: Date) {
        pace = 0
        starts = starts.map { min($0, now) }
        end = now
        write(now)
    }

    /// The words that have not begun to show take the new pace, from the last that has.
    mutating func turn(to speed: TextSpeed, _ now: Date) {
        pace = Self.pace(speed)
        guard !starts.isEmpty else { return }
        starts.removeAll { $0 > now }
        end = after(starts.count)
        write(now)
    }

    /// When the first `count` words have had their time.
    private func after(_ count: Int) -> Date {
        starts.last.map { $0 + pace * Self.weight(words[count - 1]) } ?? .distantPast
    }

    /// The row says something else, or more: the words both begin with stand as they are.
    mutating func follow(_ text: String) {
        let next = Self.words(text)
        let kept = min(starts.count, Self.common(words, next))
        words = next
        guard kept < starts.count else { return }
        starts.removeLast(starts.count - kept)
        end = after(kept)
    }

    func tells(_ text: String) -> Bool { words == Self.words(text) }

    /// All its words are the first of `other`, which has more.
    func starts(_ other: Ink) -> Bool { words.count < other.words.count && Self.common(words, other.words) == words.count }

    /// `text` begins as it does: the same line, further on or put another way.
    func opens(_ text: String) -> Bool {
        let other = Self.words(text)
        return Self.common(words, other) >= min(3, words.count, other.count)
    }

    /// How long a word takes, 1 on average over the table's own stories: a comma and a full stop take
    /// their time, and a dash alone is no word (measured over two games, 2026-12-26).
    static func weight(_ word: String) -> Double {
        let word = word.trimmingCharacters(in: .whitespacesAndNewlines)
        let last = word.last { !"»”\"’')*".contains($0) }
        let pause: Double =
            switch last {
            case ".", "!", "?", "…": 0.9
            case ",", ";", ":", "—", "–": 0.35
            default: 0
            }
        return (word.contains { $0.isLetter || $0.isNumber } ? 0.88 : 0) + pause
    }

    static func words(_ text: String) -> [String] {
        var words: [String] = []
        var spaced = true
        for character in text {
            let space = character.isWhitespace
            if words.isEmpty || (spaced && !space) { words.append("") }
            words[words.count - 1].append(character)
            spaced = space
        }
        return words
    }

    /// How many words both begin with; the space after a word does not tell it from another.
    private static func common(_ one: [String], _ other: [String]) -> Int {
        zip(one, other).prefix { $0.trimmingCharacters(in: .whitespacesAndNewlines) == $1.trimmingCharacters(in: .whitespacesAndNewlines) }
            .count
    }
}
