import Foundation
import Testing

@testable import Seat

private func output(_ frame: String) -> SeatClient.Output { SeatClient.output(of: Data(frame.utf8)) }

private func intent(_ id: String, _ intent: Wire.PlayerIntent) -> String { Wire.PageMessage.intent(.init(id: id, intent: intent)).frame }

@Suite struct DecodeTests {
    @Test func anUnknownMessageTypeIsSkippedAndTheNextApplies() {
        #expect(output(#"{"type":"weather","rain":true}"#) == .message(.unknown("weather")))
        #expect(output(#"{"type":"unnarrated"}"#) == .message(.unnarrated))
    }

    /// The `hello` hash pins every kind, so an unknown one only comes from a table of another wire.
    @Test func anUnknownEventKindDecodesByItsName() throws {
        let frame = #"{"type":"event","seq":7,"event":{"kind":"map_line","x":1}}"#
        #expect(output(frame) == .message(.event(.init(event: .unknown("map_line"), seq: 7))))
        let event = TableEvent(.unknown("map_line"))
        #expect(event.kind == nil && event.name == "map_line")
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
        let roll =
            #"{"view":"player","id":"r12","kind":"initiative","label":"initiative","outcome":"value","roller":"bren","#
            + #""advantage":"normal","#
        let die = #"{"dice":"1d20","kept":3,"results":[3],"source":"d20"}"#
        func frame(_ body: String) -> String {
            let event = #"{"kind":"roll","round":1,"scene":"s","seq":12,"text":"t","visibility":{"scope":"public"},"roll":"#
            let engine = #"{"kind":"engine","text":"t","seq":12,"roll":"r12","event":"# + event + roll + body + "}}"
            return #"{"type":"event","seq":7,"event":"# + engine + "}"
        }
        guard case .message = output(frame(#""total":5,"dice":["# + die + "]}")) else {
            Issue.record("the whole roll did not decode")
            return
        }
        for (body, why) in [
            (#""dice":["# + die + "]}", "total"),
            (#""total":"5","dice":["# + die + "]}", "total"),
            (#""total":5,"dice":[{"dice":"1d20","kept":3,"results":["x"],"source":"d20"}]}"#, "dice"),
        ] {
            guard case .fault(let fault) = output(frame(body)) else {
                Issue.record("decoded a roll with broken \(why)")
                continue
            }
            #expect(fault.seq == 7 && fault.why.contains(why), "\(fault.why)")
        }
    }

    @Test func helloReadsItsCatchUpMark() {
        let frame = #"{"type":"hello","wire":1,"hash":"h","seq":42,"run":"r","language":"en","handle":"bren","title":"T"}"#
        #expect(output(frame) == .message(.hello(.init(handle: "bren", hash: "h", language: .en, run: "r", seq: 42, title: "T", wire: 1))))
    }

    /// What the app sends, as the table's `PageMessageSchema` takes it.
    @Test func repliesAreTheTablesShape() {
        #expect(Wire.PageMessage.resume(.init(seq: 0)).frame == #"{"seq":0,"type":"resume"}"#)
        let said = intent("a1", .text(.init(suggestion: .init(edited: true, n: 2), text: "Иду")))
        #expect(said == #"{"id":"a1","intent":{"kind":"text","suggestion":{"edited":true,"n":2},"text":"Иду"},"type":"intent"}"#)
        #expect(
            intent("a2", .option(.init(number: 1))) == #"{"id":"a2","intent":{"kind":"option","number":1},"type":"intent"}"#)
        #expect(
            intent("a3", .reaction(.init(take: false)))
                == #"{"id":"a3","intent":{"kind":"reaction","take":false},"type":"intent"}"#)
        #expect(
            intent("a4", .command(.init(name: .sheet)))
                == #"{"id":"a4","intent":{"kind":"command","name":"sheet"},"type":"intent"}"#)
        #expect(intent("a5", .back) == #"{"id":"a5","intent":{"kind":"back"},"type":"intent"}"#)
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
