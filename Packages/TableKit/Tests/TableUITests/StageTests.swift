import CoreGraphics
import Foundation
import Testing

@testable import Screen
@testable import Seat
@testable import TableUI

/// The die, and the line that waits for it (design §8.1, decision 55).
@MainActor @Suite struct StageTests {
    private func screen(_ dice: String) throws -> Screen {
        let hello = Wire.HostMessage.HelloBody(handle: "bren", hash: Wire.hash, language: .en, run: "r", title: "t", wire: Wire.version)
        let roll =
            #"{"advantage":"normal","dice":[\#(dice)],"id":"r7","kind":"attack","label":"an attack roll","outcome":"hit","roller":"bren","#
            + #""total":14,"view":"player"}"#
        let event =
            #"{"event":{"kind":"roll","roll":\#(roll),"seq":4,"text":"Bren rolls an attack roll: 1d20 (9) = 14, hit.","#
            + #""visibility":{"scope":"public"}},"kind":"engine","names":{"bren":"Bren"},"own":true,"roll":"r7","seq":4,"#
            + #""text":"Bren rolls an attack roll: 1d20 (9) = 14, hit."}"#
        let told = #"{"kind":"narration","speaker":"dm","text":"The yard is quiet."}"#
        let view = try [told, event].enumerated().reduce(PageView().reduce(.message(.hello(hello)))) { view, frame in
            let body = Wire.HostMessage.EventBody(
                event: try Wire.TableEvent(json: try JSONValue(parsing: Data(frame.element.utf8))), seq: frame.offset + 1)
            return view.reduce(.message(.event(body)))
        }
        return Screen(view)
    }

    @Test func theHerosLineWaitsUntilTheDieHasStopped() throws {
        let screen = try screen(#"{"dice":"1d20","kept":9,"results":[9],"source":"d20"}"#)
        let state = TableViewState()
        state.wholeRows = true
        let line = try #require(screen.view.story.last?.id)
        #expect(state.held(screen) == line)
        #expect(StoryItem.all(screen, heldFrom: state.held(screen)).count == 1)
        state.dieStopped(on: "r6")
        #expect(state.held(screen) == line, "another roll's die")
        #expect(state.dieTurns(screen), "\"End turn\" waits for it too")
        state.dieStopped(on: "r7")
        #expect(state.held(screen) == nil)
        #expect(!state.dieTurns(screen))
        #expect(StoryItem.all(screen, heldFrom: state.held(screen)).count == 2)
    }

    /// A place that waits for the reader holds the story before the roll does.
    @Test func theEarlierOfTwoHoldsWins() throws {
        let screen = try screen(#"{"dice":"1d20","kept":9,"results":[9],"source":"d20"}"#)
        let state = TableViewState()
        state.heldFrom = 0
        #expect(state.held(screen) == 0)
    }

    /// With advantage the engine says which of the two it kept.
    @Test func theKeptDieIsTheEngines() throws {
        let screen = try screen(#"{"dice":"2d20","kept":17,"results":[4,17],"source":"d20"}"#)
        let token = try #require(screen.view.rolls["r7"])
        #expect(token.d20 == [4, 17])
        #expect(token.kept == 17)
    }

    /// The tile stands in the middle of the page. Over a tall dock it stands higher, clear of the glass it left,
    /// and never under the top bar.
    @Test func theTileStandsClearOfTheDock() {
        #expect(Stage.place(dock: 102, page: 660) == 330)
        let tall = Stage.place(dock: 322, page: 660)
        #expect(tall - Stage.tile / 2 - 322 > OneGlass.spacing)
        #expect(Stage.place(dock: 322, page: 440) + Stage.tile / 2 < 440, "the keyboard is up")
        #expect(Stage.place(dock: 120, page: 180) == 90, "no room at all: the middle")
    }

    @Test func theDieIsAD20() {
        #expect(D20.corners.count == 12)
        #expect(D20.edges.count == 30)
        #expect(D20.faces.count == 20)
    }

    /// At rest its first face looks at the reader, point up, and the number stands in its middle.
    @Test func itStopsOnAFace() {
        let face = D20.drawn(turn: 0).face
        #expect(abs(face.map(\.x).reduce(0, +)) < 0.001)
        #expect(abs(face.map(\.y).reduce(0, +)) < 0.001)
        #expect(face.map(\.y).min() == face[0].y)
        for turn in stride(from: 0, through: 9.5, by: 0.5) {
            let drawn = D20.drawn(turn: turn)
            #expect(drawn.front.count + drawn.back.count == 30)
            #expect(drawn.front.count > drawn.back.count, "the near side shows more edges, its outline with them")
            #expect((drawn.front + drawn.back).joined().allSatisfy { abs($0.x) <= 1 && abs($0.y) <= 1 }, "inside its box at \(turn)")
        }
    }
}
