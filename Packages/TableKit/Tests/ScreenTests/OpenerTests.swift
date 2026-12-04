import Foundation
import Testing

@testable import Screen
@testable import Seat

/// Swift's own opener fields (system design §6.3) on the table's AGT-159 tape: a place opens with its
/// picture and `look`, and a person's first line is where the reader meets them.
@Suite struct OpenerTests {
    private func screen(_ name: String) throws -> PageView {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Tapes/\(name).tape.jsonl")
        let hello = SeatMessage.Hello(wire: Wire.version, hash: Wire.hash, run: "tape", language: "ru", handle: "bren", title: "Mill")
        let actions = [Action.message(.hello(hello))] + (try Tape.read(Data(contentsOf: url))).map(Action.init)
        return actions.reduce(PageView()) { $0.reduce($1) }
    }

    @Test func aPlaceOpensWithItsPictureAndLook() throws {
        let openers = try screen("place-pictures-ru").story.filter { $0.beat == .plate }
        let green = try #require(openers.first { $0.picture != nil })
        #expect(green.picture?.art == "places/wend/green.jpg")
        #expect(green.picture?.focusY == 0.4)
        #expect(openers.allSatisfy { $0.look?.isEmpty == false })
    }

    @Test func aPersonIsMetOnTheirFirstLineOnly() {
        var view = PageView().reduce(
            .message(.hello(.init(wire: Wire.version, hash: Wire.hash, run: "r", language: "en", handle: "bren", title: "t"))))
        for seq in 1...3 {
            let json = try? JSONValue(
                parsing: Data(#"{"kind":"speech","speaker":"\#(seq == 2 ? "bren" : "osric")","text":"Hi \#(seq)"}"#.utf8))
            if let json, let event = try? TableEvent(json: json) { view = view.reduce(.message(.event(seq: seq, event: event))) }
        }
        #expect(view.story.map(\.meets) == [true, false, false])
    }
}
