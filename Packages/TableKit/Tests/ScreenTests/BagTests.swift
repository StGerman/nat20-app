import Foundation
import Testing

@testable import Screen
@testable import Seat

/// The bag on «Лист» (docs/inventory-design.md §4), on the table's own tape of a hero's things
/// (`contract/seat/things-tape.jsonl`, CON-117) with the panel's frames written here.
@Suite struct BagTests {
    private static let search = #""search":{"line":"Обыскать павших","says":"Обыскиваю павших."},"#

    /// The panel's frame: Bren hurt, Ilsa down, Torva whole, and a goblin who is nobody's friend.
    private func frame(_ mode: String, search: Bool = false) -> String {
        let creature = { (handle: String, side: String, health: String) in
            #"{"handle":"\#(handle)","name":"\#(handle)","side":"\#(side)","health":"\#(health)","#
                + #""conditions":[],"distance_ft":5,"in_reach":true}"#
        }
        let creatures = [creature("ilsa", "party", "down"), creature("torva", "party", "unhurt"), creature("goblin_2", "foes", "unhurt")]
        let me =
            #"{"handle":"bren","name":"Bren","hp":11,"hp_max":20,"temp_hp":0,"conditions":[],"life_state":"normal","effects":[]}"#
        let situation = #"{"mode":"\#(mode)","next":[],"me":\#(me),"creatures":[\#(creatures.joined(separator: ","))],"down":[]}"#
        return #"{"seq":0,"seat":"bren","event":{"kind":"situation",\#(search ? Self.search : "")"situation":\#(situation)}}"#
    }

    /// The table's sheet arriving in a room (`frame`), the hero asked what they do unless `asked` is false.
    private func view(_ frame: String, asked: Bool = true) throws -> PageView {
        let hello = try Goldens.lines("yard.tape.jsonl").prefix(1).map { String(bytes: $0, encoding: .utf8) ?? "" }
        let tape = try Goldens.lines("things-tape.jsonl").map { String(bytes: $0, encoding: .utf8) ?? "" }
        let lines = hello + [frame] + tape.prefix(asked ? 2 : 1)
        // Each event takes the next number, as a run numbers them.
        var seq = 0
        let numbered = lines.map { line -> String in
            guard line.contains(#""event":"#) else { return line }
            seq += 1
            return line.replacingOccurrences(of: #"^\{"seq":\d+"#, with: #"{"seq":\#(seq)"#, options: .regularExpression)
        }
        return try Tape.read(Data(numbered.joined(separator: "\n").utf8)).map(Action.init).reduce(PageView()) { $0.reduce($1) }
    }

    private func bag(_ view: PageView) throws -> BagView { try #require(Screen(view).sheet.bag) }

    @Test func theThingsStandInTheirGroupsWithTheTablesWords() throws {
        let bag = try bag(try view(frame("explore")))
        #expect(bag.onYou.map(\.name) == ["Chain Mail", "Longsword"])
        #expect(bag.purse == "54 gold.")
        #expect(bag.open)
        let cloak = try #require(bag.inPack.first)
        #expect(cloak.name == "Cloak of Protection")
        #expect(cloak.lines.count == 2)
        #expect(cloak.moves.map(\.line) == ["Put on", "Get used to it at the next rest"])
        #expect(cloak.moves.first?.says == "I put on the cloak of protection.")
        // What is worn does not change hands.
        #expect(bag.onYou.allSatisfy { $0.give == nil })
    }

    /// The fallen friend is on the list, since the potion may be for her; the goblin is not.
    @Test func aThingIsHandedToAFriendByName() throws {
        let bag = try bag(try view(frame("explore")))
        #expect(bag.friends.map(\.name) == ["Ilsa", "Torva"])
        #expect(bag.friends.map(\.health) == ["unconscious", "unhurt"])
        let potion = try #require(bag.inPack.last)
        #expect(potion.handed(to: bag.friends[0]) == "Ilsa, take the potion of healing.")
    }

    /// In a fight a row opens to its lines alone: the dock's own moves use a thing there (R7).
    @Test func aFightTakesTheButtonsAway() throws {
        let bag = try bag(try view(frame("combat")))
        #expect((bag.onYou + bag.inPack).allSatisfy { $0.moves.isEmpty && $0.give == nil })
        #expect(bag.inPack.first?.lines.isEmpty == false)
        #expect(!bag.open)
    }

    @Test func aButtonWaitsForTheTableToAsk() throws {
        #expect(try bag(try view(frame("explore"), asked: false)).open == false)
    }

    @Test func theSearchLineStandsOnlyWhileTheTableOffersIt() throws {
        let search = try Screen(view(frame("explore", search: true))).chrome.dock.search
        #expect(search == SearchLine(line: "Обыскать павших", says: "Обыскиваю павших."))
        #expect(try Screen(view(frame("explore"))).chrome.dock.search == nil)
        #expect(try Screen(view(frame("explore", search: true), asked: false)).chrome.dock.search == nil)
        #expect(try Screen(view(frame("combat", search: true))).chrome.dock.search == nil)
    }

    /// A tape from before the bag keeps the sheet's own text, its equipment line included.
    @Test func anOlderTableKeepsItsText() throws {
        let tape = try Goldens.lines("yard.tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }
        let view = try Tape.read(tape).map(Action.init).reduce(PageView()) { $0.reduce($1) }
        let sheet = Screen(view).sheet
        #expect(sheet.bag == nil)
        #expect(sheet.stats + sheet.rest == sheet.rows)
    }

    /// The bag takes the place of the text's own lines on the things and the purse.
    @Test func theTextDoesNotRepeatTheBag() {
        let rows: [SheetView.Row] = [
            .tiles([.init(label: "Здоровье", value: "11 из 20")]), .parts(label: "Кошелёк", parts: ["54 золотых."]),
            .parts(label: "Снаряжение", parts: ["кольчуга (на тебе)"]), .parts(label: "Черты", parts: ["Второе дыхание"]),
        ]
        var sheet = SheetView(title: nil, sub: nil, later: false, rows: rows)
        sheet.bag = BagView(onYou: [], inPack: [], purse: "54 золотых, 70 медных.", friends: [], open: true)
        #expect(sheet.rest == [rows[3]])
        #expect(sheet.stats == [rows[0]])
        let empty = SheetView.Row.parts(label: nil, parts: ["Кошелёк пуст."])
        sheet = SheetView(title: nil, sub: nil, later: false, rows: [empty, rows[3]])
        sheet.bag = BagView(onYou: [], inPack: [], purse: "Кошелёк пуст.", friends: [], open: true)
        #expect(sheet.rest == [rows[3]])
    }

    @Test func onlyWhatTheHeroTookIsFound() throws {
        let view = try view(frame("explore"))
        let loot = { (to: String, goods: String) in
            try JSONValue(parsing: Data(#"{"kind":"ledger","reason":"loot","from":"goblin","to":"\#(to)","what":\#(goods)}"#.utf8))
        }
        let sabre = #"{"kind":"item","item":"scimitar","quantity":1}"#
        #expect(view.isFound(try loot("bren", sabre)))
        #expect(!view.isFound(try loot("ilsa", sabre)))
        #expect(!view.isFound(try loot("bren", #"{"kind":"coins","copper":70}"#)))
    }
}
