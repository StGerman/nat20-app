import ArtCache
import Foundation
import Seat
import SignIn
import Synchronization
import TableLink
import Testing

@testable import Screen
@testable import Stories

/// What the phone writes down while the player sits at a table, and when it lets go of it (spec §5.3a).
@MainActor @Suite struct ShelfTests {
    private let place = FileManager.default.temporaryDirectory.appendingPathComponent("shelf-\(UUID().uuidString)")
    private let store = MemoryStore()
    private var folder: StoryFolder { StoryFolder(place) }

    /// A table with this seat token, 32 digits of it.
    private func link(_ digit: Character, port: Int = 7_000) throws -> TableLink {
        try #require(
            TableLink(
                "fineprint://table?host=mac.local&port=\(port)&token=\(String(repeating: digit, count: 32))&peer=\(String(repeating: "f", count: 64))"
                    + "&via=https://relay.example&pass=sesame"))
    }

    /// A table's screen: this run, at this place, with a drawing of it; over when `over`, and then
    /// with what the table says becomes of the story, `then` its next adventure.
    private func screen(
        _ run: String, at name: String = "yard", over: Bool = false, story: String = "", then: String? = nil
    ) throws -> Screen {
        var lines = [
            #"{"message":{"type":"hello","handle":"bren","hash":"\#(Wire.hash)","language":"en","names":{"bren":"Bren"},"#
                + #""run":"\#(run)","title":"Mill","wire":1}}"#,
            #"{"event":{"kind":"situation","place":{"name":"\#(name)","plan":"p","plate":"p.jpg","#
                + #""drawing":{"light":"\#(name)-l","dark":"\#(name)-d"}}},"seat":"bren","seq":1}"#,
            #"{"message":{"type":"ask","id":"a1","prompt":{"kind":"explore"}},"seat":"bren"}"#,
        ]
        let next = then.map { #","then":"\#($0)""# } ?? ""
        if over { lines.append(#"{"event":{"kind":"end","text":"It is over.","story":"\#(story)"\#(next)},"seat":"bren","seq":2}"#) }
        let actions = try Tape.read(Data(lines.joined(separator: "\n").utf8)).map(Action.init)
        return Screen(actions.reduce(PageView()) { $0.reduce($1) })
    }

    private func shelf(_ store: SecretStore? = nil) -> Shelf {
        Shelf(store: store ?? self.store, folder: folder)
    }

    @Test func aTableBecomesAStoryWithItsPicturesAndItsWayBack() async throws {
        let (shelf, art, link) = (shelf(), Art(), try link("a"))
        shelf.sat(at: link)
        #expect(shelf.lastTable == link)
        shelf.tell(try screen("mill"), from: link, art: art.cache)
        #expect(shelf.list.stories.map(\.id) == ["mill"])
        #expect(shelf.link(of: "mill") == link && shelf.lastTable == nil)
        await shelf.fetching?.task.value
        #expect(shelf.pictures == 2)
        #expect(folder.picture(.light, of: "mill") == Data("yard-l".utf8) && folder.has(.face, of: "mill"))
        let again = self.shelf()
        #expect(again.list == shelf.list && again.link(of: "mill") == link, "the next launch finds it")
    }

    /// A cloud story is known by the lobby's id: every opening has another link and another run.
    @Test func aCloudStoryIsKeptByItsIdAndItsLinkIsNot() async throws {
        let (shelf, art) = (shelf(), Art())
        shelf.tell(try screen("run-1"), from: try link("a"), cloud: "s1", art: art.cache)
        shelf.tell(try screen("run-2", at: "mill"), from: try link("b"), cloud: "s1", art: art.cache)
        #expect(shelf.list.stories.map(\.id) == ["s1"] && shelf.list.stories.first?.place == "mill")
        #expect(shelf.link(of: "s1") == nil && store.get(.stories) == nil && shelf.lastTable == nil)
        #expect(self.shelf().list == shelf.list, "the next launch finds it with no link")
        shelf.left(try screen("run-2", over: true), at: try link("b"), cloud: "s1")
        #expect(shelf.list.stories.isEmpty)
    }

    @Test func theLobbySaysWhichCloudStoriesThereAre() async throws {
        let (shelf, art) = (shelf(), Art())
        shelf.tell(try screen("mac"), from: try link("a"), art: art.cache)
        shelf.tell(try screen("run-1"), from: try link("b"), cloud: "s1", art: art.cache)
        shelf.tell(try screen("run-2"), from: try link("c"), cloud: "s2", art: art.cache)
        func told(_ id: String, _ place: String, ago: TimeInterval) -> Story {
            Story(id: id, title: "T", hero: "", heroName: "Wren", place: place, drawing: nil, played: .now - ago, cloud: true)
        }
        shelf.agree(with: [told("s1", "lane", ago: 60), told("s3", "inn", ago: 86_400)])
        #expect(shelf.list.stories.map(\.id) == ["s1", "mac", "s3"])
        #expect(shelf.list.stories.first?.place == "yard", "what the phone saw itself stays")
        shelf.agree(with: [told("s1", "lane", ago: -7_200)])
        #expect(shelf.list.stories.map(\.id) == ["s1", "mac"] && shelf.list.stories.first?.place == "lane", "played on elsewhere")
        shelf.agree(with: [])
        #expect(shelf.list.stories.map(\.id) == ["mac"] && self.shelf().list == shelf.list)
    }

    /// The seat token and the relay's pass are in the Keychain only.
    @Test func noFileHoldsAnythingOfTheLink() async throws {
        let (shelf, art) = (shelf(), Art())
        shelf.tell(try screen("mill"), from: try link("c"), art: art.cache)
        await shelf.fetching?.task.value
        #expect(shelf.pictures == 2)
        let files = try #require(FileManager.default.enumerator(at: place, includingPropertiesForKeys: nil)).compactMap { $0 as? URL }
        let texts = files.compactMap { try? Data(contentsOf: $0) }.compactMap { String(bytes: $0, encoding: .utf8) }
        #expect(texts.count == 4)
        for secret in ["cccccccc", "ffffffff", "sesame", "mac.local", "relay.example"] {
            #expect(!texts.contains { $0.contains(secret) } && !files.contains { $0.path.contains(secret) })
        }
    }

    /// The table tells many screens a second; one with no picture for this hero is not asked on each of them.
    @Test func aTableWithoutAPictureIsNotAskedOnEveryScreen() async throws {
        let (shelf, art, link) = (shelf(), Art(serves: []), try link("a"))
        for _ in 0..<50 { shelf.tell(try screen("mill"), from: link, art: art.cache) }
        await shelf.fetching?.task.value
        for _ in 0..<50 { shelf.tell(try screen("mill"), from: link, art: art.cache) }
        #expect(shelf.fetching == nil && art.asked == ["portraits/bren.jpg", "yard-l"])
        shelf.tell(try screen("mill", at: "cellar"), from: link, art: art.cache)
        await shelf.fetching?.task.value
        #expect(art.asked.count == 4, "another place is asked for at once")
    }

    @Test func anotherPlaceTakesTheOldDrawingAway() async throws {
        let (shelf, art, link) = (shelf(), Art(), try link("a"))
        shelf.tell(try screen("mill"), from: link, art: art.cache)
        await shelf.fetching?.task.value
        #expect(shelf.pictures == 2)
        shelf.tell(try screen("mill", at: "cellar"), from: link, art: art.cache)
        #expect(!folder.has(.light, of: "mill"))
        await shelf.fetching?.task.value
        #expect(folder.picture(.dark, of: "mill") == Data("cellar-d".utf8))
    }

    /// The table has no drawing of the yard, and the player is in the cellar before it says so.
    @Test func aPlaceLeftWhileItsDrawingIsAskedForHoldsNothingUp() async throws {
        let gate = Gate()
        let (shelf, art, link) = (shelf(), Art(serves: ["cellar-l", "cellar-d"], gate: gate), try link("a"))
        try folder.keep(Data([1]), as: .face, of: "mill")
        shelf.tell(try screen("mill"), from: link, art: art.cache)
        let task = try #require(shelf.fetching?.task)
        await gate.reached()
        shelf.tell(try screen("mill", at: "cellar"), from: link, art: art.cache)
        await gate.open()
        await task.value
        #expect(art.asked == ["yard-l", "cellar-l", "cellar-d"] && folder.picture(.light, of: "mill") == Data("cellar-l".utf8))
    }

    /// The first picture is held on its way until the story is off the list.
    @Test func aStoryTakenOffWhileItsPicturesComeKeepsNone() async throws {
        let gate = Gate()
        let (shelf, art) = (shelf(), Art(gate: gate))
        shelf.tell(try screen("mill"), from: try link("a"), art: art.cache)
        let task = try #require(shelf.fetching?.task)
        await gate.reached()
        shelf.remove("mill")
        await gate.open()
        await task.value
        #expect(shelf.list.stories.isEmpty && store.get(.stories) == nil && shelf.pictures == 0)
        #expect(try FileManager.default.contentsOfDirectory(atPath: place.path) == ["stories.json"])
    }

    /// Its pictures went with it, so the same table sat at again brings them again, at once.
    @Test func aStoryTakenOffAndSatAtAgainHasItsPictures() async throws {
        let (shelf, art, link) = (shelf(), Art(), try link("a"))
        shelf.tell(try screen("mill"), from: link, art: art.cache)
        await shelf.fetching?.task.value
        // This screen finds every picture here, and the next do not look.
        shelf.tell(try screen("mill"), from: link, art: art.cache)
        shelf.remove("mill")
        #expect(!folder.has(.face, of: "mill"))
        shelf.tell(try screen("mill"), from: link, art: art.cache)
        await shelf.fetching?.task.value
        #expect(folder.has(.light, of: "mill") && folder.has(.dark, of: "mill") && folder.has(.face, of: "mill"))
    }

    /// The plan's limit stops a game, and the story goes on when it is over.
    @Test func aStoryThatOnlyStoppedStays() throws {
        let (shelf, art, link) = (shelf(), Art(), try link("a"))
        let stopped = try screen("mill", over: true, story: "waits")
        shelf.tell(stopped, from: link, art: art.cache)
        shelf.left(stopped, at: link)
        #expect(shelf.list.stories.map(\.id) == ["mill"] && shelf.link(of: "mill") == link)
    }

    /// The player who leaves on the next adventure's title page comes back to it by the same table (CON-156).
    @Test func aStoryThatAnotherFollowsStays() throws {
        let (shelf, art, link) = (shelf(), Art(), try link("a"))
        let ending = try screen("prologue", over: true, then: "The Silent Mill")
        shelf.tell(ending, from: link, art: art.cache)
        shelf.left(ending, at: link)
        #expect(shelf.list.stories.map(\.id) == ["prologue"] && shelf.story(at: link) == "prologue")
        shelf.tell(try screen("mill"), from: link, art: art.cache)
        #expect(shelf.list.stories.map(\.id) == ["mill"], "the next adventure takes its place")
    }

    /// The table names another run each time it opens a story, so the last page of one it can't open does too.
    @Test func aStoryThatCanNotBeOpenedGoesWithItsOldName() throws {
        let (shelf, art, link) = (shelf(), Art(), try link("a"))
        shelf.tell(try screen("mill"), from: link, art: art.cache)
        shelf.left(try screen("mill.3", over: true, story: "lost"), at: link)
        #expect(shelf.list.stories.isEmpty && store.get(.stories) == nil)
    }

    /// An app closed before the ending was read finds the story again; leaving the table lets it go.
    @Test func aStoryThatIsOverGoesWhenThePlayerLeaves() throws {
        let (shelf, art, link) = (shelf(), Art(), try link("a"))
        shelf.tell(try screen("mill"), from: link, art: art.cache)
        let ending = try screen("mill", over: true)
        shelf.tell(ending, from: link, art: art.cache)
        #expect(self.shelf().link(of: "mill") == link)
        shelf.left(try screen("mill"), at: link)
        #expect(shelf.list.stories.count == 1, "a table left in the middle stays")
        shelf.left(ending, at: try self.link("b"))
        #expect(shelf.list.stories.count == 1, "another table's word ends no story of this one")
        shelf.left(ending, at: link)
        #expect(shelf.list.stories.isEmpty && self.shelf().list.stories.isEmpty && store.get(.stories) == nil)
    }

    @Test func oneTableIsOneStory() throws {
        let (shelf, art) = (shelf(), Art())
        shelf.tell(try screen("mill"), from: try link("a"), art: art.cache)
        shelf.tell(try screen("wend"), from: try link("b"), art: art.cache)
        shelf.tell(try screen("mill.2"), from: try link("a", port: 7_001), art: art.cache)
        #expect(shelf.list.stories.map(\.id) == ["mill.2", "wend"], "opened again under another run")
        #expect(shelf.link(of: "mill") == nil)
    }

    /// Another table that says it plays a story this phone has does not become the way back to it.
    @Test func aStoryKeepsItsWayBackFromAnotherTable() throws {
        let (shelf, art, mine, other) = (shelf(), Art(), try link("a"), try link("b"))
        shelf.tell(try screen("mill"), from: mine, art: art.cache)
        shelf.sat(at: other)
        shelf.tell(try screen("mill", at: "cellar"), from: other, art: art.cache)
        #expect(shelf.link(of: "mill") == mine && shelf.list.stories.first?.place == "yard")
        #expect(shelf.lastTable == other)
    }

    /// Nothing is said to be kept until it is: the last table stays the way back.
    @Test func aRefusalKeepsTheLastTable() throws {
        let (art, link) = (Art(), try link("a"))
        let keychain = Refusing()
        let first = shelf(keychain)
        first.sat(at: link)
        keychain.refuses.withLock { $0 = true }
        first.tell(try screen("mill"), from: link, art: art.cache)
        #expect(first.list.stories.isEmpty && first.lastTable == link)
        keychain.refuses.withLock { $0 = false }
        first.tell(try screen("mill"), from: link, art: art.cache)
        #expect(first.list.stories.count == 1 && first.lastTable == nil, "the next screen tries again")

        // A file where the folder should be: the disk refuses.
        let blocked = place.appendingPathComponent("blocked")
        try Data().write(to: blocked)
        let second = Shelf(store: MemoryStore(), folder: StoryFolder(blocked))
        second.sat(at: link)
        second.tell(try screen("mill"), from: link, art: art.cache)
        #expect(second.list.stories.isEmpty && second.lastTable == link)
    }

    @Test func aStoryAndItsLinkComeTogetherOrNotAtAll() throws {
        let (shelf, art) = (shelf(), Art())
        shelf.tell(try screen("mill"), from: try link("a"), art: art.cache)
        // A phone set up from a backup: the list, and no Keychain.
        #expect(self.shelf(MemoryStore()).list.stories.isEmpty)
        // A list that can't be read says nothing about the links.
        let file = place.appendingPathComponent("stories.json")
        try Data("{".utf8).write(to: file)
        _ = self.shelf()
        #expect(store.get(.stories) != nil)
        // The app installed anew: the Keychain, and no list.
        try FileManager.default.removeItem(at: place)
        _ = self.shelf()
        #expect(store.get(.stories) == nil)
    }
}

/// A table's pictures: each is its own path's bytes, and what was asked for is counted.
private final class Art: Sendable {
    let cache: ArtCache
    private let paths: Paths
    var asked: [String] { paths.asked.withLock { $0 } }

    /// With `gate`, every picture waits on its way until the gate is open.
    init(serves: [String]? = nil, gate: Gate? = nil) {
        let paths = Paths()
        self.paths = paths
        cache = ArtCache(
            token: "", address: { URL(string: "http://mac.local/art/\($0)") },
            carry: { path, _ in
                paths.asked.withLock { $0.append(path) }
                await gate?.pass()
                let there = serves?.contains(path) ?? true
                return ArtCache.Answer(status: there ? 200 : 404, etag: nil, data: Data(path.utf8))
            }, configuration: .ephemeral)
    }

    private final class Paths: Sendable {
        let asked = Mutex<[String]>([])
    }
}

/// Holds whoever passes until it is opened, and tells when the first one stands at it.
private actor Gate {
    private var isOpen = false
    private var held: [CheckedContinuation<Void, Never>] = []
    private var watchers: [CheckedContinuation<Void, Never>] = []

    func pass() async {
        if isOpen { return }
        await withCheckedContinuation { continuation in
            held.append(continuation)
            watchers.forEach { $0.resume() }
            watchers = []
        }
    }

    func reached() async {
        if held.isEmpty { await withCheckedContinuation { watchers.append($0) } }
    }

    func open() {
        isOpen = true
        held.forEach { $0.resume() }
        held = []
    }
}

private final class Refusing: SecretStore {
    private let store = MemoryStore()
    let refuses = Mutex(false)

    func get(_ key: SecretKey) -> String? { store.get(key) }
    func set(_ key: SecretKey, _ value: String?) throws {
        if refuses.withLock({ $0 }) { throw CancellationError() }
        try store.set(key, value)
    }
}
