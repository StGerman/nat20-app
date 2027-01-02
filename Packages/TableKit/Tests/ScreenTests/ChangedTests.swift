import Foundation
import Testing

@testable import Screen
@testable import Seat

/// Who is away, who magic made larger or smaller, who is inside another, and what slime has worn
/// (nat20-table CON-163), on the table's own tape: the spider's jaunt with Kit in the cube, the sheet,
/// and a round later.
@Suite struct ChangedTests {
    private func views(_ other: (String) -> String = { $0 }) throws -> [PageView] {
        let hello = Data(
            #"{"message":{"type":"hello","wire":1,"hash":"\#(Wire.hash)","run":"r","language":"en","handle":"bren","title":""}}"#.utf8)
        let tape = try ([hello] + Goldens.lines("changed-tape.jsonl")).reduce(into: Data()) { $0 += $1 + [10] }
        var view = PageView()
        let read = Data(other(String(bytes: tape, encoding: .utf8) ?? "").utf8)
        return try Tape.read(read).map(Action.init).map { action in
            view = view.reduce(action)
            return view
        }
    }

    private func moments(_ other: (String) -> String = { $0 }) throws -> [(yard: Yard, diorama: Diorama)] {
        try views(other).reduce(into: []) { all, view in
            if case .yard(let yard) = view.lens(), let next = view.diorama(), all.last?.diorama != next { all.append((yard, next)) }
        }
    }

    @Test func whoIsAwayIsALineAndHasNoPlace() throws {
        let moments = try moments()
        let away = try #require(moments.first?.yard.away?.first)
        #expect(away.line == "Phase spider vanished, may come back" && away.foe && away.kind == "Phase Spider")
        #expect(moments[0].diorama.tokens.allSatisfy { $0.handle != away.handle })
        let back = try #require(moments.last)
        #expect(back.yard.away == nil)
        #expect(back.diorama.tokens.contains { $0.handle == away.handle && $0.standing })
    }

    @Test func whoIsInsideLiesInTheMiddleOfTheOtherAndOverIt() throws {
        let diorama = try #require(try moments().first?.diorama)
        let kit = try #require(diorama.tokens.firstIndex { $0.handle == "kit" })
        let cube = try #require(diorama.tokens.firstIndex { $0.handle == "gelatinous_cube" })
        #expect(kit > cube)
        #expect(diorama.tokens[kit].lies == diorama.tokens[cube].lies)
        let eye = diorama.opening(CGSize(width: 430, height: 932), top: 160, dock: 190)
        #expect(eye.disc(of: diorama.tokens[kit]).width < eye.disc(of: diorama.tokens[cube]).width * 0.7)
        // Both names are there, and neither over the other.
        let lettering = Diorama.Lettering(
            size: 13, words: { $0.name + ($0.changed.map { ", \($0.word)" } ?? "") }, width: { Double($0.count) * 7.5 })
        let names = diorama.names(from: eye, lettering).filter { ["kit", "gelatinous_cube"].contains($0.id) }
        #expect(names.count == 2 && !names[0].box.intersects(names[1].box))
    }

    @Test func twoInsideOneLieSideBySide() throws {
        let (alone, inside) = (
            #""wolf":{"word":"half the size","size":"smaller"}"#, #""wolf":{"word":"inside","inside":"gelatinous_cube"}"#
        )
        let diorama = try #require(try moments { $0.replacingOccurrences(of: alone, with: inside) }.first?.diorama)
        let lies = try ["kit", "gelatinous_cube", "wolf"].map { handle in
            try #require(diorama.tokens.first { $0.handle == handle }).lies
        }
        #expect(lies[0].apart(lies[2]) == 2 && lies[0].apart(lies[1]) == 1 && lies[2].apart(lies[1]) == 1)
    }

    @Test func whoMagicMadeLargerOrSmallerIsDrawnSoAndSaysSo() throws {
        let yard = try #require(try moments().first?.yard)
        let torva = try #require(yard.who.first { $0.handle == "torva" })
        #expect(torva.label.text == "Torva, twice the size" && torva.name == "Torva")
        #expect(try #require(torva.changed).times > 1)
        #expect(try #require(yard.who.first { $0.handle == "wolf" }?.changed).times < 1)
        #expect(yard.me.changed == nil)
    }

    @Test func aWornThingSaysSoInItsClosedRow() throws {
        let bag = try #require(try views().compactMap { $0.bagView() }.last)
        #expect(bag.onYou.map(\.worn) == ["damaged", "damaged"])
        #expect(bag.inPack.allSatisfy { $0.worn == nil })
    }
}
