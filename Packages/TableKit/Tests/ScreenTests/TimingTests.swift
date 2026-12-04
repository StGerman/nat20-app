import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The timings of system design N3 and N4, reported and never gated: every tape replayed from
/// nothing, each to its last screen, as a rebuild after a kill does.
@Suite struct TimingTests {
    @Test func reduceAndRebuildTimesAreReported() throws {
        var messages = 0
        var longest = 0
        var decoding = Duration.zero
        var reducing = Duration.zero
        let clock = ContinuousClock()
        for tape in Goldens.tapes {
            let lines = try Goldens.lines("\(tape).tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }
            var actions: [Action] = []
            decoding += try clock.measure { actions = try Tape.read(lines).map(Action.init) }
            var view = PageView()
            reducing += clock.measure {
                view = actions.reduce(PageView()) { $0.reduce($1) }
                _ = Screen(view)
            }
            messages += actions.count
            longest = max(longest, view.story.count)
        }
        let each = reducing / max(messages, 1)
        let line =
            "Screen: \(messages) messages decoded in \(decoding), reduced to their screens in \(reducing), \(each) a message;"
            + " longest story \(longest) rows (N3, N4)"
        print(line)
        if let summary = ProcessInfo.processInfo.environment["GITHUB_STEP_SUMMARY"], let file = FileHandle(forWritingAtPath: summary) {
            file.seekToEndOfFile()
            file.write(Data("- \(line)\n".utf8))
        }
        #expect(messages > 0)
    }
}
