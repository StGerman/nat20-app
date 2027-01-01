import Foundation
import Seat
import Testing

@testable import Screen
@testable import Stories

/// The phone's own list of stories (nat20-table `docs/design/your-stories-design.md`): what it takes from a
/// recorded table, in what order it stands, and what it never holds.
@Suite struct StoriesTests {
    private let now = Date(timeIntervalSince1970: 1_798_500_000)

    /// The screens of a recorded table, message by message.
    private func screens(_ tape: String) throws -> [Screen] {
        let goldens = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Goldens")
        var view = PageView()
        return try Tape.read(Data(contentsOf: goldens.appendingPathComponent("\(tape).tape.jsonl"))).map(Action.init).map { action in
            view = view.reduce(action)
            return Screen(view)
        }
    }

    private func story(_ id: String, _ played: Date, place: String = "The mill yard") -> Story {
        Story(id: id, title: "The Silent Mill", hero: "torva", heroName: "Torva", place: place, drawing: nil, played: played)
    }

    @Test func aStoryIsWhatTheSeatWasTold() throws {
        let told = try screens("place-pictures-ru").compactMap { Story($0, now: now) }
        let last = try #require(told.last)
        #expect((last.id, last.hero, last.heroName, last.played) == ("place-pictures-ru", "bren", "Bren", now))
        let places = told.map(\.place).reduce(into: [String]()) { if $0.last != $1 { $0.append($1) } }
        #expect(places.first == "Площадь в Вендфорде")
        #expect(places.contains("Дорога к мельнице"))
        #expect(told.first?.drawing == .init(light: "chapter/wend/light/wendford_well.webp", dark: "chapter/wend/dark/wendford_well.webp"))
    }

    @Test func thereIsNoStoryBeforeAPlaceNorAfterTheEnd() throws {
        #expect(try screens("place-pictures-ru").first.flatMap { Story($0, now: now) } == nil, "the greeting names no place")
        let over = try #require(try screens("the-way-back-ru").last)
        #expect(over.isOver)
        #expect(Story(over, now: now) == nil)
    }

    /// Another adventure follows at the same table, so there is a way on (CON-156).
    @Test func aGameThatGoesOnAsAnotherIsStillAStory() throws {
        var view = try #require(try screens("place-pictures-ru").last).view
        (view.dock, view.follows) = (.ended(text: "The road ends here.", left: nil), "The Silent Mill")
        #expect(!Screen(view).isOver)
        #expect(Story(Screen(view), now: now)?.id == "place-pictures-ru")
        view.follows = nil
        #expect(Screen(view).isOver)
    }

    @Test func theStoryPlayedLastStandsFirst() {
        var list = StoryList([story("b", now + 100), story("a", now)])
        list.keep(story("a", now + 200))
        #expect(list.stories.map(\.id) == ["a", "b"])
        list.remove("a")
        #expect(list.stories.map(\.id) == ["b"])
    }

    @Test func theSameWordsAreKeptOnceAMinute() {
        var list = StoryList()
        let kept = [
            story("a", now), story("a", now + 30), story("a", now + 30, place: "The mill cellar"),
            story("a", now + 100, place: "The mill cellar"),
        ].map { list.keep($0) }
        #expect(kept == [true, false, true, true], "a new place is kept at once")
        #expect(list.stories.count == 1)
    }

    @Test func aStoryBackInPlayIsFirstAtOnce() {
        var list = StoryList([story("b", now + 10), story("a", now)])
        let kept = list.keep(story("a", now + 20))
        #expect(kept)
        #expect(list.stories.first?.id == "a")
    }

    @Test func theFolderGivesBackWhatItWasGivenAndLetsItGo() throws {
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("stories-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: place) }
        let folder = StoryFolder(place)
        #expect(folder.list() == StoryList())
        let list = StoryList([story("../a", now)])
        try folder.keep(list)
        try folder.keep(Data([1]), as: .face, of: "../a")
        #expect(StoryFolder(place).list() == list)
        #expect(folder.picture(.face, of: "../a") == Data([1]))
        #expect(folder.has(.face, of: "../a") && !folder.has(.light, of: "../a"))
        let inside = try FileManager.default.contentsOfDirectory(atPath: place.path).sorted()
        #expect(inside == ["stories.json", "story-%2E%2E%2Fa"], "an id never leaves the folder")
        #expect(!folder.has(.face, of: "..-a") && !folder.has(.face, of: "%2E%2E%2Fa"), "nor shares another's")
        folder.drop(of: "../a")
        #expect(folder.picture(.face, of: "../a") == nil && !folder.has(.face, of: "../a"))
    }

    /// Another story kept while the phone's clock was ahead does not stay first, nor is every screen written down.
    @Test func aClockPutRightChangesNoOrder() {
        var list = StoryList([story("ahead", now + 86_400), story("a", now)])
        #expect([list.keep(story("a", now + 20)), list.keep(story("a", now + 21))] == [true, false])
        #expect(list.stories.map(\.id) == ["a", "ahead"])
    }

    /// The file as the first version writes it; a story of another version's is left out.
    @Test func aStoryThatCannotBeReadLeavesTheOthers() throws {
        let kept =
            #"{"stories":[{"id":"new"},{"id":"a","title":"The Silent Mill","hero":"torva","heroName":"Torva","#
            + #""place":"The mill yard","drawing":{"light":"l.webp","dark":"d.webp"},"played":820192800}]}"#
        let list = try JSONDecoder().decode(StoryList.self, from: Data(kept.utf8))
        #expect(list.stories.map(\.id) == ["a"])
        #expect(list.stories.first?.drawing?.dark == "d.webp")
    }

    @Test func aListThatCannotBeReadIsNotTakenForAnEmptyOne() throws {
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("stories-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: place) }
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: place.appendingPathComponent("stories.json"))
        #expect(StoryFolder(place).list() == nil)
    }
}

/// The lines of a story, in both languages.
@Suite struct StoryWordsTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 7_200) ?? .current
        return calendar
    }()

    private let english = StoryWords(russian: false, calendar: calendar)
    private let russian = StoryWords(russian: true, calendar: calendar)

    /// 2026-12-`day` at `hour`, where 29 is a Tuesday.
    private func time(_ day: Int, _ hour: Int) throws -> Date {
        try #require(Self.calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)))
    }

    private func story(_ place: String = "The mill yard", hero: String = "Torva", played: Date = .distantPast) -> Story {
        Story(id: "a", title: "The Silent Mill", hero: "torva", heroName: hero, place: place, drawing: nil, played: played)
    }

    @Test func thePageSaysWhoYouAreAndWhereYouLeftOff() {
        #expect(english.line(story()) == "You are Torva,\nand you left off at the mill yard.")
        #expect(english.line(story("Pell's mill")) == "You are Torva,\nand you left off at Pell's mill.")
        #expect(russian.line(story("Двор мельницы", hero: "Торва")) == "Ты Торва, и закладка лежит здесь:\nДвор мельницы.")
        #expect(english.row(story()) == "Torva · The mill yard")
    }

    @Test func aStorySaysWhenItWasPlayed() throws {
        let now = try time(29, 21)
        let said = [(29, 1), (28, 23), (28, 13), (28, 9), (28, 2), (27, 20), (23, 20), (22, 20)].map { day, hour in
            (day: day, hour: hour)
        }
        let lines = try said.map { english.played(story(played: try time($0.day, $0.hour)), now: now) }
        #expect(
            lines == [
                "Played today", "Played yesterday evening", "Played yesterday afternoon", "Played yesterday morning", "Played yesterday",
                "Played on Sunday", "Played on Wednesday", "Played on 22 December",
            ])
        let russians = try said.map { russian.played(story(played: try time($0.day, $0.hour)), now: now) }
        #expect(
            russians == [
                "Играли сегодня", "Играли вчера вечером", "Играли вчера днём", "Играли вчера утром", "Играли вчера", "Играли в воскресенье",
                "Играли в среду", "Играли 22 декабря",
            ])
    }
}
