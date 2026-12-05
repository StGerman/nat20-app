import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The party's map on the table's MAP-40 tape (`party-map-ru`, nat20-table #596): the screen keeps the
/// last map sent, and new company ink gets one story line, after the narration that told the deed.
@Suite struct PartyMapTests {
    private func replay() throws -> [PageView] {
        let tape = try Goldens.lines("party-map-ru.tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }
        var view = PageView()
        return try Tape.read(tape).map(Action.init).map { action in
            view = view.reduce(action)
            return view
        }
    }

    @Test func theMapIsKeptWithItsSheetsAndMark() throws {
        let map = try #require(try replay().last?.partyMap)
        #expect(map.open == "area")
        #expect(map.sheets.map(\.id) == ["area", "region"])
        let area = try #require(map.sheets.first)
        #expect(area.mark?.count == 2)
        #expect(area.light == "map/wend/area-light.webp")
        let piece = try #require(area.pieces.first)
        #expect(map.art(piece, dark: true) == "map/wend/pieces/ru/dark/\(piece.id).webp")
    }

    @Test func newInkIsOneLineAfterTheNarrationThatToldIt() throws {
        let views = try replay()
        let last = try #require(views.last)
        #expect(last.mapNotes.count == 1)
        let note = try #require(last.mapNotes.first)
        #expect(note.fresh.contains("area.strike.mill.0"))
        let row = try #require(last.story.first { $0.id == note.after })
        #expect(row.beat == .narration)
        // The first maps carry no fresh ink: no line before the deed was told.
        #expect(views.first { !$0.mapNotes.isEmpty }?.story.count == last.story.count)
    }
}

/// A frame with new ink, replaced by a frame without a map before its narration, keeps the ink.
@Test func aReplacedFrameKeepsItsMap() throws {
    let map = try JSONValue(parsing: Data(#"{"open":"area","pieces_art":"p","fresh":["area.line.x"],"sheets":[]}"#.utf8))
    let first = try TableEvent(json: JSONValue(parsing: Data(#"{"kind":"situation","text":""}"#.utf8)).setting("map", map))
    let second = try TableEvent(json: JSONValue(parsing: Data(#"{"kind":"situation","text":""}"#.utf8)))
    #expect(carryingMap(from: first, to: second)?.body["map"] == map)
    #expect(carryingMap(from: second, to: first) == nil)
}
