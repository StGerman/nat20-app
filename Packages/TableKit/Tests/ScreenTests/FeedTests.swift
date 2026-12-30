import Foundation
import Testing

@testable import Screen
@testable import Seat

private func message(_ frame: String) throws -> Action {
    .message(try JSONDecoder().decode(Wire.HostMessage.self, from: Data(frame.utf8)))
}

private func hello(seq: Int) -> String {
    #"{"type":"hello","wire":\#(Wire.version),"hash":"\#(Wire.hash)","seq":\#(seq),"run":"r","language":"en","handle":"bren","title":"T"}"#
}

private func narration(_ seq: Int) -> String {
    #"{"type":"event","seq":\#(seq),"event":{"kind":"narration","speaker":"dm","text":"Line \#(seq)."}}"#
}

private func info(_ title: String) -> String {
    #"{"type":"event","seq":1,"event":{"kind":"info","title":"\#(title)","text":"The last moment was lost."}}"#
}

@Suite struct FeedTests {
    @Test func catchingUpPublishesNothingUntilTheMark() async throws {
        let feed = Feed()
        #expect(await feed.apply([try message(hello(seq: 3)), try message(narration(1)), try message(narration(2))]) == nil)
        #expect(await feed.catchingUp)
        let screen = await feed.apply([try message(narration(3))])
        #expect(screen?.view.story.map(\.text) == ["Line 1.", "Line 2.", "Line 3."])
    }

    /// What the phone missed lands whole; what is told before the player's eyes is written out (decision 46).
    @Test func theScreenKnowsWhatWasToldBeforeItCaughtUp() async throws {
        let feed = Feed()
        await feed.apply([try message(hello(seq: 2)), try message(narration(1)), try message(narration(2))])
        #expect(await feed.apply([try message(narration(3))])?.toldBefore == 2)
        // The phone was away for two lines.
        await feed.apply([try message(hello(seq: 5)), try message(narration(4)), try message(narration(5))])
        #expect(await feed.apply([try message(narration(6))])?.toldBefore == 5)
        // It missed nothing, then sat down at another table's story.
        #expect(await feed.apply([try message(hello(seq: 6))])?.toldBefore == 5)
        let other = hello(seq: 0).replacingOccurrences(of: #""run":"r""#, with: #""run":"r2""#)
        #expect(await feed.apply([try message(other), try message(narration(1))])?.toldBefore == 0)
    }

    /// The line for a lost moment has no title, and no heading is drawn over it.
    @Test func aLineWithNoTitleHasNoHeading() async throws {
        let titles: [(title: String, heading: String?)] = [("", nil), ("This scene starts again", "This scene starts again")]
        for (title, heading) in titles {
            let feed = Feed()
            let shown = await feed.apply([try message(hello(seq: 0)), try message(info(title))])
            #expect(shown?.view.story.last?.text == "The last moment was lost.")
            #expect(shown?.view.story.last?.title == heading)
        }
    }

    /// A story begun before: until its table says something of its own, it is still being opened.
    @Test func aStoryIsOpeningUntilItsTableSpeaks() async throws {
        let ask = #"{"type":"ask","id":"a1","prompt":{"kind":"explore"}}"#
        let said = #"{"type":"event","seq":2,"event":{"kind":"said","intent":{"kind":"text","text":"I wait."},"text":"I wait."}}"#
        let thinks = #"{"type":"busy","on":"The Narrator is thinking","who":["dm"],"lands":"dm"}"#
        let page = [try message(hello(seq: 2)), try message(narration(1)), try message(ask), try message(said)]
        for speaks in [thinks, narration(3), ask] {
            let feed = Feed()
            #expect(await feed.apply(page)?.waiting?.opening == true)
            #expect(await feed.apply([try message(speaks)])?.waiting?.opening != true)
            // The same table after a lost line: it was open all along.
            #expect(await feed.apply([try message(hello(seq: 2))])?.waiting?.opening == false)
        }
        #expect(await Feed().apply([try message(hello(seq: 0))])?.waiting?.opening == false, "a new story")
    }

    @Test func aFaultStopsTheScreenWithItsSeqKept() async throws {
        let feed = Feed()
        await feed.apply([try message(hello(seq: 0)), try message(narration(1))])
        await feed.stop("event field text is missing")
        await feed.apply([try message(narration(2))])
        #expect(await feed.lastSeq == 1)
        #expect(await feed.fault == "event field text is missing")
    }

    @Test func anUnknownKindIsSkippedAndTheNextApplies() async throws {
        let feed = Feed()
        let later = #"{"type":"event","seq":2,"event":{"kind":"map_line","x":1}}"#
        let screen = await feed.apply([
            try message(hello(seq: 0)), try message(narration(1)), try message(later), try message(narration(3)),
        ])
        #expect(screen?.view.story.map(\.text) == ["Line 1.", "Line 3."])
        #expect(await feed.lastSeq == 3)
    }

    @Test func anotherWireIsRefused() async throws {
        let feed = Feed(built: Built(wire: 1, hash: "another"))
        let screen = await feed.apply([try message(hello(seq: 0)), try message(narration(1))])
        #expect(screen?.view.refused != nil)
        // A table well into its run: the refusal still shows instead of waiting for a mark it never reaches.
        let late = await Feed(built: Built(wire: 1, hash: "another")).apply([try message(hello(seq: 40)), try message(narration(1))])
        #expect(late?.view.refused != nil)
        #expect(screen?.view.story.isEmpty == true)
    }

    /// A roll from before the catch-up mark was shown long ago: the caught-up screen has no die on its stage.
    @Test func catchingUpLeavesTheStageEmpty() async throws {
        let tape = try Goldens.lines("yard.tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }
        let actions = try Tape.read(tape).map(Action.init)
        var live = PageView()
        var staged: Int?
        for (index, action) in actions.enumerated() {
            live = live.reduce(action)
            if live.stage != nil { staged = index; break }
        }
        let at = try #require(staged)
        let feed = Feed()
        let hello = try message(hello(seq: live.seq))
        let messages = actions[1...at].filter { if case .message = $0 { true } else { false } }
        let screen = await feed.apply([hello] + messages)
        #expect(screen != nil)
        #expect(screen?.view.stage == nil)
    }

    /// Every d20 the hero rolls goes on the stage: `own` marks only those of the player's turn in a fight, and a
    /// check out of one comes without it. Initiative stays off: it comes before the fight it opens.
    @Test func everyRollOfTheHerosGoesOnTheStage() throws {
        let tape = try Goldens.lines("the-way-back-ru.tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }
        var view = PageView()
        var thrown: [String] = []
        for action in try Tape.read(tape).map(Action.init) {
            view = view.reduce(action)
            if let roll = view.stage.flatMap({ view.rolls[$0] }) {
                #expect(roll.by == view.me)
                thrown.append(roll.kind)
                view = view.settled()
            }
        }
        #expect(thrown == ["skill_check", "attack", "skill_check"])
        #expect(view.rolls.values.contains { $0.by == view.me && $0.kind == "initiative" })
    }

    /// The engine words a roll in English only, and a Russian table's own line names it anyway.
    @Test func aRollSheetInRussianHasNoEnglish() throws {
        for (tape, title) in [("yard.tape.jsonl", "Bren · an attack roll vs "), ("night-wolves-ru.tape.jsonl", "Брен")] {
            let lines = try Goldens.lines(tape).reduce(into: Data()) { $0 += $1 + [10] }
            let view = try Tape.read(lines).map(Action.init).reduce(PageView()) { $0.reduce($1) }
            let roll = try #require(view.rolls.values.first { $0.by == view.me && $0.kind == "attack" })
            #expect(tape.contains("-ru") ? view.title(of: roll) == title : view.title(of: roll).hasPrefix(title))
            #expect(roll.text.hasPrefix(roll.roller))
        }
    }

    /// `settle` clears only the roll it names: a newer roll on the stage stays until it was shown.
    @Test func settleNamesItsRoll() async throws {
        let feed = Feed()
        await feed.apply([try message(hello(seq: 0))])
        #expect(await feed.settle("r99") == nil)
    }
}
