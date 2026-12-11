import Foundation
import Testing

import Relay
@testable import Seat

/// The tapes and the wire pair the table wrote (Tests/Goldens/, ci/pull-goldens.sh).
enum Goldens {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(
        "Goldens")

    static var tapes: [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { $0.hasSuffix(".tape.jsonl") }.map { String($0.dropLast(".tape.jsonl".count)) }.sorted()
    }

    static func data(_ name: String) throws -> Data { try Data(contentsOf: folder.appendingPathComponent(name)) }

    static func lines(_ tape: String) throws -> [Data] {
        try data("\(tape).tape.jsonl").split(separator: UInt8(ascii: "\n")).map { Data($0) }
    }
}

@Suite struct TapeTests {
    @Test func theGoldensHoldTheStartingTapes() {
        #expect(
            Goldens.tapes == [
                "green", "narrated-fight-ru", "night-wolves-ru", "party-map-ru", "place-pictures-ru", "the-way-back-ru", "yard",
            ])
    }

    /// Every recorded message decodes, and writes back as the table wrote it.
    @Test(arguments: Goldens.tapes) func everyLineDecodesAndWritesBack(_ tape: String) throws {
        let lines = try Goldens.lines(tape)
        let read = try Tape.read(try Goldens.data("\(tape).tape.jsonl"))
        #expect(read.count == lines.count)
        for (line, decoded) in zip(lines, read) {
            let again = try Tape.encoder.encode(decoded)
            #expect(String(bytes: again, encoding: .utf8) == String(bytes: line, encoding: .utf8))
        }
    }

    /// No line of a starting tape is a kind this app does not know: a tape that brings one is a new feature.
    @Test(arguments: Goldens.tapes) func everyKindIsKnown(_ tape: String) throws {
        for line in try Tape.read(try Goldens.data("\(tape).tape.jsonl")) {
            switch line {
            case .message(.unknown(let type), _): Issue.record("unknown message \(type)")
            case .message(.event(let body), _):
                if case .unknown(let kind) = body.event { Issue.record("unknown event \(kind)") }
            case .message(.ask(let ask), _):
                if case .unknown(let kind) = ask.prompt { Issue.record("unknown prompt \(kind)") }
            default: break
            }
        }
    }

    @Test func wireGeneratedMatchesTheTablesPair() throws {
        let wire = try JSONDecoder().decode([String: JSONValue].self, from: try Goldens.data("wire.json"))
        #expect(wire["version"]?.number == Double(Wire.version))
        #expect(wire["hash"]?.string == Wire.hash)
    }

    /// The relay's hand-written messages sign with the hash the table's contract crate made for them.
    @Test func theRelayWireIsTheTablesPair() {
        #expect(RelayWire.version == Wire.relayVersion)
        #expect(RelayWire.hash == Wire.relayHash)
    }

    @Test func eachTapeOpensWithTheTablesHello() throws {
        for tape in Goldens.tapes {
            guard case .message(.hello(let hello), _) = try Tape.read(try Goldens.data("\(tape).tape.jsonl")).first else {
                Issue.record("\(tape) does not open with hello")
                continue
            }
            #expect(hello.wire == Wire.version && hello.hash == Wire.hash)
        }
    }

    @Test func actionsReadAndWrite() throws {
        let text = #"{"action":"answered"}\#n{"action":"settle"}\#n{"action":"replaced","text":"Иду"}\#n"#
        let lines = try Tape.read(Data(text.utf8))
        #expect(lines == [.answered, .settle, .replaced("Иду")])
        #expect(String(bytes: try Tape.write(lines), encoding: .utf8) == text)
    }

    @Test func aBrokenLineIsNamed() {
        let text = #"{"action":"answered"}\#n{"seq":2,"event":{"kind":"narration","speaker":1}}\#n"#
        #expect { try Tape.read(Data(text.utf8)) } throws: { ($0 as? Tape.Broken)?.line == 2 }
    }
}
