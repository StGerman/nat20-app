import Foundation
import Testing

@testable import Screen
@testable import Seat

/// A fight opens (design §7.2, decision 42): who stands against the player and where, and the stop
/// until they go in (spec R2b), on the table's own tapes.
@Suite struct FightOpeningTests {
    private func actions(_ tape: String) throws -> [Action] {
        try Tape.read(try Goldens.lines("\(tape).tape.jsonl").reduce(into: Data()) { $0 += $1 + [10] }).map(Action.init)
    }

    /// The tape up to and with the line that opens its fight, and the place of that line.
    private func opened(_ tape: String) throws -> (view: PageView, at: Int) {
        var view = PageView()
        for (index, action) in try actions(tape).enumerated() {
            view = view.reduce(action)
            if !view.fights.isEmpty { return (view, index) }
        }
        throw CocoaError(.fileReadCorruptFile)
    }

    @Test func theYardsFoesStandByTheirPlaces() throws {
        let fight = try #require(try opened("yard").view.fights.first)
        #expect(fight.foes.map(\.names) == ["Goblin 1, 2", "Goblin 3, 4", "Wolf 1, 2, 3"])
        #expect(fight.foes.map(\.spot) == [.by("the woodpile"), .by("the mill door"), .by("the kennel")])
        #expect(fight.foes.first?.each == [.init(handle: "goblin_1", name: "Goblin 1"), .init(handle: "goblin_2", name: "Goblin 2")])
        #expect(fight.start == nil, "every one of them was shown before")
        #expect(fight.first == "goblin 4")
        // After the yard's opening line, the last one told.
        #expect(fight.after == 0)
    }

    /// The wolves came with the card, and so did the merchant's horse, who fights on the party's side:
    /// nobody is called a foe until the table's next panel shows who is who. It reaches the stop too.
    @Test func whoCameWithTheFightIsNamedOnceTheTableShowsThem() async throws {
        let (view, at) = try opened("night-wolves-ru")
        #expect(view.fights.first?.foes.isEmpty == true)
        #expect(view.fights.first?.first == "лошадь 1")
        let feed = Feed()
        await feed.apply(Array(try actions("night-wolves-ru")[...at]))
        var stop: Screen?
        for action in try actions("night-wolves-ru")[(at + 1)...].prefix(20) { stop = await feed.apply([action]) }
        #expect(stop?.fightWaits == true)
        #expect(stop?.view.story == view.story, "nothing else of what followed")
        let foes = try #require(stop?.view.fights.first?.foes)
        #expect(foes.map(\.names).joined(separator: "; ").contains("Волк"))
        #expect(foes.flatMap(\.each).map(\.handle).sorted() == ["wolf_1", "wolf_2"])
        #expect(!foes.contains { $0.spot == nil }, "and by what they stand")
        #expect(await feed.enterFight()?.view.fights.first?.foes == foes)
    }

    @Test func aFoeWithinReachIsBesideYouAndOneByNothingIsInTheOpen() throws {
        let yard = try situation(foes: ["wolf_1": (5, 0), "wolf_2": (40, 0), "boss": (-30, 2)], anchors: ["the well": (-30, 10)])
        let view = greeted().reduce(yard).reduce(try started(["bren", "wolf_1", "wolf_2", "boss"], seq: 2))
        #expect(view.fights.first?.foes.map(\.spot) == [.beside, .by("the well"), .open])
        #expect(view.fights.first?.foes.map(\.names) == ["Wolf 1", "Boss", "Wolf 2"])
        // The player goes first: no name.
        #expect(view.fights.first?.first == nil)
    }

    @Test func namesThatDifferByNumberShareTheirWord() {
        #expect(together(["Goblin 1", "Goblin 2", "Boss", "Goblin 5"]) == "Goblin 1, 2, Boss, Goblin 5")
        #expect(together(["Wolf"]) == "Wolf")
        #expect(together(["Grey Wolf 1", "Grey Wolf 12"]) == "Grey Wolf 1, 12")
    }

    // MARK: the stop

    /// Cut at every message after the fight opened: the screen is the stop's, and after the tap the reducer's own.
    @Test(arguments: ["yard", "narrated-fight-ru", "night-wolves-ru", "the-way-back-ru"])
    func nothingOfTheFightShowsUntilTheReaderGoesIn(_ tape: String) async throws {
        let actions = try actions(tape)
        let (view, at) = try opened(tape)
        let feed = Feed()
        let stop = try #require(await feed.apply(Array(actions[...at])))
        #expect(stop.fightWaits)
        #expect(stop.view.story == view.story)
        #expect(stop.waiting?.row == nil)
        #expect(stop.chrome.fight == false)
        // The player's own acts are not in the way: the tapes hold them where the fight had already begun.
        let after = actions[(at + 1)...].prefix(60)
        let own = after.firstIndex { if case .message = $0 { false } else { true } } ?? after.endIndex
        // Only the block may still learn who came with the fight.
        for action in after[..<own] {
            var now = try #require(await feed.apply([action]))
            now.view.fights = stop.view.fights
            #expect(now == stop)
        }
        let through = after[..<own].reduce(view) { $0.reduce($1) }
        #expect(await feed.enterFight() == Screen(through))
        #expect(await feed.enterFight() == nil)
    }

    @Test func aFightFromBeforeThePlayerJoinedStopsNothing() async throws {
        let feed = Feed()
        let screen = await feed.apply([hello(seq: 3)] + (try fight()).dropFirst())
        #expect(screen?.fightWaits == false)
        #expect(screen?.view.fights.count == 1)
        #expect(screen?.view.story.count == 1)
    }

    /// The phone lost its socket for a moment while the fight waited: the table sends what followed again.
    @Test func aSecondSocketNeitherStartsTheFightNorTellsItTwice() async throws {
        let feed = Feed()
        await feed.apply(try fight())
        #expect(await feed.lastSeq == 2)
        let again = await feed.apply([hello(seq: 4), try told(3), try told(4)])
        #expect(again?.fightWaits == true)
        #expect(again?.view.story.isEmpty == true)
        let fight = await feed.enterFight()
        #expect(fight?.view.story.map(\.text) == ["Line 3.", "Line 4."])
        #expect(fight?.fightWaits == false)
    }

    /// The fight opened while the phone was away: the reader has not seen it, so it still waits for them.
    @Test func aFightThatOpenedWhileThePhoneWasAwayWaits() async throws {
        let feed = Feed()
        await feed.apply([hello(seq: 0), try situation(foes: ["wolf_1": (30, 0)])])
        let back = await feed.apply([hello(seq: 3), try started(["wolf_1", "bren"], seq: 2), try told(3)])
        #expect(back?.fightWaits == true)
        #expect(await feed.enterFight()?.view.story.map(\.text) == ["Line 3."])
    }

    @Test func anotherRunOrAnotherPhoneLetsTheFightGo() async throws {
        let open = try fight()
        let feed = Feed()
        await feed.apply(open)
        let other = await feed.apply([hello(seq: 0, run: "another")])
        #expect(other?.fightWaits == false)
        #expect(other?.view.story.isEmpty == true)
        let taken = Feed()
        await taken.apply(open)
        let gone = await taken.apply([.replaced("Another phone is at the table.")])
        #expect(gone?.fightWaits == false)
        #expect(gone?.view.story.map(\.text) == ["Line 3."])
    }

    /// The wire broke after the fight opened: what came before the break is still told on the tap.
    @Test func aFaultKeepsWhatCameBeforeIt() async throws {
        let feed = Feed()
        await feed.apply(try fight())
        await feed.stop("event field text is missing")
        #expect(await feed.apply([try told(4)])?.fightWaits == true)
        #expect(await feed.enterFight()?.view.story.map(\.text) == ["Line 3."])
    }

    // MARK: messages

    private func hello(seq: Int, run: String = "r") -> Action {
        let body = Wire.HostMessage.HelloBody(
            handle: "bren", hash: Wire.hash, language: .en, names: ["bren": "Bren"], run: run, seq: seq, title: "t", wire: Wire.version)
        return .message(.hello(body))
    }

    private func greeted() -> PageView { PageView().reduce(hello(seq: 0)) }

    private func event(_ seq: Int, _ body: String) throws -> Action {
        let frame = #"{"type":"event","seq":\#(seq),"event":\#(body)}"#
        return .message(try JSONDecoder().decode(Wire.HostMessage.self, from: Data(frame.utf8)))
    }

    private func told(_ seq: Int) throws -> Action {
        try event(seq, #"{"kind":"narration","speaker":"dm","text":"Line \#(seq)."}"#)
    }

    /// The first frame of a scene: its foes and landmarks in feet from the player, who stands at 0, 0.
    private func situation(foes: [String: (Int, Int)], anchors: [String: (Int, Int)] = [:]) throws -> Action {
        let feet = { (at: (Int, Int)) in #"{"x_ft":\#(at.0),"y_ft":\#(at.1),"z_ft":0}"# }
        let whole = #""health":"unhurt","conditions":[],"distance_ft":30,"in_reach":false"#
        let creatures = foes.keys.sorted().map { #"{"handle":"\#($0)","name":"\#($0)","side":"hostile",\#(whole)}"# }.joined(separator: ",")
        let hero = #"{"handle":"bren","name":"Bren","hp":20,"hp_max":20,"temp_hp":0,"conditions":[],"life_state":"conscious","effects":[]}"#
        let stand = foes.map { #""\#($0.key)":\#(feet($0.value))"# }.joined(separator: ",")
        let marks = anchors.map { #"{"id":"mark","name":"\#($0.key)","position_ft":\#(feet($0.value))}"# }.joined(separator: ",")
        let positions = #"{"me":\#(feet((0, 0))),"creatures":{\#(stand)},"anchors":[\#(marks)]}"#
        return try event(
            1,
            #"{"kind":"situation","situation":{"mode":"explore","next":[],"down":[],"me":\#(hero),"creatures":[\#(creatures)]},"#
                + #""positions":\#(positions)}"#)
    }

    private func started(_ order: [String], seq: Int) throws -> Action {
        let names = order.map { handle in
            let name = handle.split(separator: "_").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
            return #""\#(handle)":"\#(name)""#
        }
        let fighters = order.map { #""\#($0)""# }.joined(separator: ",")
        let start =
            #"{"kind":"combat_started","round":1,"scene":"s","seq":1,"text":"Combat begins.","visibility":{"scope":"public"},"#
            + #""participants":[\#(fighters)]}"#
        return try event(
            seq, #"{"kind":"engine","seq":1,"text":"Combat begins.","names":{\#(names.joined(separator: ","))},"event":\#(start)}"#)
    }

    /// The table up to a fight, the player joined from its start, and one line of the fight.
    private func fight() throws -> [Action] {
        [hello(seq: 0), try situation(foes: ["wolf_1": (30, 0)]), try started(["wolf_1", "bren"], seq: 2), try told(3)]
    }
}
