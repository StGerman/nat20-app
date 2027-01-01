import Foundation
import Testing

@testable import Cloud

/// The New story page (nat20-table `docs/design/your-stories-design.md` §5): who may play which story.
@Suite struct NewStoryTests {
    private let mill = Lobby.Offer(hero: .init(id: "bren", name: "Bren"), id: "the_silent_mill", line: "It stands still.", title: "Mill")
    /// It begins a road, and has no hero of its own.
    private let birthday = Lobby.Offer(id: "the_lodgers_birthday", line: "A party.", title: "Birthday")

    private func hero(_ id: String, story: String? = nil, travelled: Bool = false) -> Lobby.OwnHero {
        .init(id: id, level: 1, name: id.capitalized, species: "human", story: story, trade: "fighter", travelled: travelled)
    }

    @Test func aStoryBeginsWithItsOwnHeroUntilThePlayerPicksAnother() {
        let wren = hero("wren")
        var page = NewStory(adventures: [mill, birthday], heroes: [wren])
        #expect(page.who == .theirs(.init(id: "bren", name: "Bren")))
        #expect(page.asking(in: .en, request: "r1") == .new(.init(adventure: mill.id, language: .en, request: "r1")))
        page.pick(.own(wren))
        #expect(page.asking(in: .ru, request: "r2") == .new(.init(adventure: mill.id, hero: "wren", language: .ru, request: "r2")))
        page.pick(birthday)
        #expect(page.who == .own(wren), "the pick goes on to the next story")
        page.pick(.new)
        #expect(page.asking(in: .en, request: "r3") == .arrivals(.init(language: .en)))
    }

    @Test func aHeroIsInOneStoryAtATimeAndBeginsARoadOnce() {
        let (busy, old) = (hero("korney", story: "s1"), hero("wren", travelled: true))
        var page = NewStory(adventures: [mill, birthday], heroes: [busy, old])
        page.pick(.own(busy))
        #expect(page.who == .theirs(.init(id: "bren", name: "Bren")), "a hero in a story can't be picked")
        page.pick(.own(old))
        #expect(page.who == .own(old))
        page.pick(birthday)
        #expect(!page.mayPlay(.own(old)) && page.who == .new, "nobody may begin that road but a new hero")
        page.pick(mill)
        #expect(page.who == .own(old), "the pick comes back with the story that can have it")
    }

    @Test func aHeroMadeMeanwhileIsWhoThePlayerIs() {
        let (wren, hale) = (hero("wren"), hero("hale"))
        var page = NewStory(adventures: [mill, birthday], heroes: [wren])
        page.pick(birthday)
        let next = page.renewed(adventures: [mill, birthday], heroes: [hale, wren])
        #expect(next.adventure == birthday && next.who == .own(hale))
        #expect(next.renewed(adventures: [mill, birthday], heroes: [hale, wren]).who == .own(hale))
        let gone = next.renewed(adventures: [mill], heroes: [wren])
        #expect(gone.adventure == mill && gone.who == .theirs(.init(id: "bren", name: "Bren")))
    }

    @Test func withNoStoryOfferedThereIsNothingToBegin() {
        #expect(NewStory(adventures: [], heroes: []).asking(in: .en, request: "r") == nil)
    }
}
