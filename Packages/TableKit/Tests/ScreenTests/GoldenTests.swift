import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The table's golden screens (Tests/Goldens/, ci/pull-goldens.sh): each tape replayed through the
/// Swift reducer must give the page's screen at every checkpoint, key for key both ways (system
/// design §6.1).
enum Goldens {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(
        "Goldens")

    static var tapes: [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { $0.hasSuffix(".tape.jsonl") }.map { String($0.dropLast(".tape.jsonl".count)) }.sorted()
    }

    static func lines(_ name: String) throws -> [Data] {
        try Data(contentsOf: folder.appendingPathComponent(name)).split(separator: UInt8(ascii: "\n")).map { Data($0) }
    }
}

/// Keys the Swift screen writes that the page's never does (§6.3): each feature PR names its own here.
let swiftOnly: Set<String> = [
    "picture", "look", "underlay", "partyMap", "mapNotes", "targetHandle", "moveName", "targetName", "targetInReach", "moveKind",
    "opensPick", "usesLeft", "healthBand", "fightLines", "mainMade", "bonusLeft", "moveHeals", "chapterDrawing", "daylight",
    "going", "pickBack", "pickNote", "bag", "powers", "search", "found",
    // The page's bar turned at a quarter, this one at half (decision 40, `HealthTests`).
    "low",
    // Who is thinking and whose line comes next (decision 38, `WaitingTests`).
    "thinking", "waiting",
    // A fight as it opened, and the stop before it (decision 42, `FightOpeningTests`).
    "fights", "fightWaits",
    // What was told before the phone caught up, and is not written out word by word (decision 46, `FeedTests`).
    "toldBefore",
    // Which of two dice counts, and the die on the stage for every roll of the hero's, where the page's was for
    // those of their own turn in a fight (decision 55, `StageTests`).
    "kept", "stage",
    // The adventure that follows at the same table (CON-156, `FollowingTests`).
    "follows",
    // Each creature as the panel last listed it (CON-85, `DioramaTests`).
    "met",
]

/// The first path where two values differ, or nil when they are the same.
func difference(_ want: JSONValue?, _ got: JSONValue?, at path: String = "") -> String? {
    switch (want, got) {
    case (.object(let wanted)?, .object(let made)?):
        for key in Set(wanted.keys).union(made.keys).sorted() where !swiftOnly.contains(key) {
            if let diff = difference(wanted[key], made[key], at: "\(path).\(key)") { return diff }
        }
        return nil
    case (.array(let wanted)?, .array(let made)?):
        guard wanted.count == made.count else { return "\(path): \(wanted.count) items, Swift \(made.count)" }
        for (index, pair) in zip(wanted, made).enumerated() {
            if let diff = difference(pair.0, pair.1, at: "\(path)[\(index)]") { return diff }
        }
        return nil
    default:
        return want == got ? nil : "\(path): \(describe(want)), Swift \(describe(got))"
    }
}

private func describe(_ value: JSONValue?) -> String {
    guard let value, let data = try? Tape.encoder.encode(value) else { return "nothing" }
    return String(bytes: data.prefix(200), encoding: .utf8) ?? "not UTF-8"
}

@Suite struct GoldenTests {
    @Test(arguments: Goldens.tapes) func everyCheckpointIsThePagesScreen(_ tape: String) throws {
        let actions = try Tape.read(try Goldens.lines("\(tape).tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }).map(Action.init)
        var view = PageView()
        var story: [JSONValue] = []
        var rolls: [String: JSONValue] = [:]
        var applied = 0
        var checked = 0
        for line in try Goldens.lines("\(tape).screens.jsonl") {
            let golden = try JSONValue(parsing: line)
            let step = golden["step"]?.int ?? 0
            while applied <= step {
                view = view.reduce(actions[applied])
                applied += 1
            }
            // The golden holds the story from `storyFrom` on and only the rolls new or changed.
            story = Array(story.prefix(golden["storyFrom"]?.int ?? 0)) + (golden["screen"]?["view"]?["story"]?.array ?? [])
            rolls.merge(golden["screen"]?["view"]?["rolls"]?.object ?? [:]) { _, new in new }
            let want = golden["screen"].map { screen in
                screen.setting("view", screen["view"]?.setting("story", .array(story)).setting("rolls", .object(rolls)))
            }
            let got = try JSONValue(parsing: Tape.encoder.encode(Screen(view)))
            if let diff = difference(want, got) {
                Issue.record("\(tape) step \(step): \(diff)")
                return
            }
            checked += 1
        }
        #expect(checked > 0)
    }
}
