import Foundation
import Testing

@testable import Seat

private func output(_ frame: String) -> SeatClient.Output { SeatClient.output(of: Data(frame.utf8)) }

@Suite struct DecodeTests {
    @Test func anUnknownMessageTypeIsSkippedAndTheNextApplies() {
        #expect(output(#"{"type":"weather","rain":true}"#) == .message(.unknown(type: "weather")))
        #expect(output(#"{"type":"unnarrated"}"#) == .message(.unnarrated))
    }

    @Test func anUnknownEventKindDecodesWhole() throws {
        guard case .message(.event(7, let event)) = output(#"{"type":"event","seq":7,"event":{"kind":"map_line","x":1}}"#) else {
            Issue.record("not an event")
            return
        }
        #expect(event.kind == nil && event.name == "map_line" && event.body["x"]?.number == 1)
    }

    @Test(arguments: [
        #"{"type":"event","seq":3,"event":{"kind":"narration","speaker":1,"text":"x"}}"#,
        #"{"type":"event","seq":3,"event":{"kind":"engine","text":"x"}}"#,
        #"{"type":"event","seq":3,"event":{"kind":"options","lines":[],"choices":[],"preset":"one"}}"#,
    ])
    func aKnownKindWithABrokenBodyIsAFault(_ frame: String) {
        guard case .fault(let fault) = output(frame) else {
            Issue.record("decoded")
            return
        }
        #expect(fault.seq == 3)
        #expect(fault.kind == "narration" || fault.kind == "engine" || fault.kind == "options")
    }

    @Test func aKnownMessageWithABrokenBodyIsAFault() {
        for (frame, kind) in [
            (#"{"type":"answering","on":"yes"}"#, "answering"), (#"{"type":"ask","id":"a1","prompt":{"options":[]}}"#, "ask"),
        ] {
            guard case .fault(let fault) = output(frame) else {
                Issue.record("decoded \(frame)")
                continue
            }
            #expect(fault.kind == kind && fault.seq == nil)
        }
    }

    @Test func aRollWithoutItsTotalOrWithBrokenDiceIsAFault() {
        let roll = #"{"view":"player","id":"r1","kind":"attack","label":"Sword","outcome":"hit","roller":"bren","#
        for (body, why) in [
            (#""dice":[{"dice":"1d20","results":[12]}]}"#, "total"),
            (#""total":"14","dice":[{"dice":"1d20","results":[12]}]}"#, "total"),
            (#""total":14,"dice":[{"dice":"1d20","results":["x"]}]}"#, "dice"),
        ] {
            let engine = #"{"kind":"engine","text":"t","seq":3,"roll":"r1","event":{"kind":"roll","roll":"#
            let frame = #"{"type":"event","seq":7,"event":"# + engine + roll + body + "}}}"
            guard case .fault(let fault) = output(frame) else {
                Issue.record("decoded a roll with broken \(why)")
                continue
            }
            #expect(fault.seq == 7 && fault.why.contains(why))
        }
    }

    @Test func helloReadsItsCatchUpMark() {
        let frame = #"{"type":"hello","wire":1,"hash":"h","seq":42,"run":"r","language":"en","handle":"bren","title":"T"}"#
        #expect(output(frame) == .message(.hello(.init(wire: 1, hash: "h", seq: 42, run: "r", language: "en", handle: "bren", title: "T"))))
    }

    /// What the app sends, as the table's `PageMessageSchema` takes it.
    @Test func repliesAreTheTablesShape() {
        #expect(SeatReply.resume(seq: 0).frame == #"{"seq":0,"type":"resume"}"#)
        let said = SeatReply.intent(id: "a1", intent: .text("Иду", suggestion: .init(row: 2, edited: true))).frame
        #expect(said == #"{"id":"a1","intent":{"kind":"text","suggestion":{"edited":true,"n":2},"text":"Иду"},"type":"intent"}"#)
        #expect(
            SeatReply.intent(id: "a2", intent: .option(1)).frame == #"{"id":"a2","intent":{"kind":"option","number":1},"type":"intent"}"#)
        #expect(
            SeatReply.intent(id: "a3", intent: .reaction(take: false)).frame
                == #"{"id":"a3","intent":{"kind":"reaction","take":false},"type":"intent"}"#)
        #expect(
            SeatReply.intent(id: "a4", intent: .command(.sheet)).frame
                == #"{"id":"a4","intent":{"kind":"command","name":"sheet"},"type":"intent"}"#)
        #expect(SeatReply.intent(id: "a5", intent: .back).frame == #"{"id":"a5","intent":{"kind":"back"},"type":"intent"}"#)
    }

    @Test func theReaderTakesEscapesNumbersAndNesting() throws {
        let text = #"{"a":["\u00e9\ud83d\ude00\n\"",-1.5e2,true,null,{}],"b":{"c":[]}}"#
        let value = try JSONValue(parsing: Data(text.utf8))
        #expect(value["a"]?.array == [.string("é😀\n\""), .number(-150), .bool(true), .null, .object([:])])
        #expect(value["b"]?["c"] == .array([]))
        #expect(throws: (any Error).self) { try JSONValue(parsing: Data(#"{"a":1,}"#.utf8)) }
        #expect(throws: (any Error).self) { try JSONValue(parsing: Data(#"[1] 2"#.utf8)) }
    }
}
