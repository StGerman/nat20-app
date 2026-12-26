import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The spells and features on «Лист» and the moves' own lines (table CHR-33).
@Suite struct PowersTests {
    private static let text = """
        Кит: человек, паладин, уровень 2
        Здоровье 18 из 18 · Защита 19
        Ячейки заклинаний: круг 1: 2 из 2
        Простые заклинания: Указание
        Заклинания: Благословение (круг 1, удерживать)
        Умения: Возложение рук, Odd
        """
    private static let told = #""told":{"guidance":"Коснись друга.","bless":"До трёх друзей.","lay":"Вернуть здоровье."},"#

    /// Kit's sheet as the table sends it, with what each power does unless `told` is false.
    private func sheet(told: Bool = true) throws -> SheetView {
        let body = #"""
            {"sheet":{"spells":[
              {"id":"bless","name":"Bless","level":1,"concentration":true},
              {"id":"guidance","name":"Guidance","level":0,"concentration":true}],
            "features":[{"id":"lay","name":"Lay On Hands"},{"id":"odd","name":"Odd"}]},
            \#(told ? Self.told : "")"shown":{"bless":"Благословение","guidance":"Указание","lay":"Возложение рук"}}
            """#
        let hello = try Goldens.lines("night-wolves-ru.tape.jsonl").prefix(1)
        var view = try Tape.read(hello.reduce(into: Data()) { $0 += $1 }).map(Action.init).reduce(PageView()) { $0.reduce($1) }
        var mark = SheetMark(title: "Лист", text: Self.text, number: 1, me: view.meMark, at: 0)
        mark.powers = try JSONValue(parsing: Data(body.utf8))
        view.sheet = mark
        return view.sheetView()
    }

    private func labels(_ sheet: SheetView) -> [String?] {
        sheet.rest.map { row in
            guard case .parts(let label, _) = row else { return nil }
            return label
        }
    }

    @Test func eachPowerSaysWhatItDoes() throws {
        let powers = try #require(try sheet().powers)
        #expect(powers.cantrips == [.init(key: "0 guidance", name: "Указание", side: nil, line: "Коснись друга.")])
        #expect(powers.spells == [.init(key: "0 bless", name: "Благословение", side: "круг 1, удерживать", line: "До трёх друзей.")])
        #expect(powers.features.map(\.name) == ["Возложение рук", "Odd"])
        #expect(powers.features.map(\.line) == ["Вернуть здоровье.", nil])
    }

    /// The rows that open stand in place of the text's own lines; the slots' line stays.
    @Test func theTextDoesNotSayThemTwice() throws {
        #expect(labels(try sheet()) == ["Ячейки заклинаний"])
    }

    @Test func anOlderTableKeepsItsText() throws {
        let sheet = try sheet(told: false)
        #expect(sheet.powers == nil)
        #expect(labels(sheet) == ["Ячейки заклинаний", "Простые заклинания", "Заклинания", "Умения"])
    }

    /// The table's own sheet of Bren, who has no spells.
    @Test func theTablesSheetReachesTheRows() throws {
        let tape = try Goldens.lines("yard.tape.jsonl").prefix(1) + Goldens.lines("things-tape.jsonl").prefix(1)
        let view = try Tape.read(Data(tape.joined(separator: Data("\n".utf8))))
            .map(Action.init).reduce(PageView()) { $0.reduce($1) }
        let powers = try #require(Screen(view).sheet.powers)
        #expect(powers.cantrips.isEmpty && powers.spells.isEmpty)
        #expect(powers.features.first { $0.name == "Second Wind" }?.line?.isEmpty == false)
    }

    /// A spell with a row for each target tells what it does once.
    @Test func aMoveIsToldOnItsFirstRow() {
        let move = { (number: Int, id: String) in Chrome.Move(number: number, id: id, label: "\(id) \(number)", summary: "Does \(id).") }
        let group = DockChrome.Sheet.Group(moves: [move(1, "bless"), move(2, "bless"), move(3, "dash")])
        #expect(group.moves.map(group.told) == ["Does bless.", nil, "Does dash."])
    }
}
