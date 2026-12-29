import Foundation
import Seat
import SignIn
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

    /// A table's screen: this run, at this place, with a drawing of it; over when `over`.
    private func screen(_ run: String, at name: String = "yard", over: Bool = false) throws -> Screen {
        var lines = [
            #"{"message":{"type":"hello","handle":"bren","hash":"\#(Wire.hash)","language":"en","names":{"bren":"Bren"},"#
                + #""run":"\#(run)","title":"Mill","wire":1}}"#,
            #"{"event":{"kind":"situation","place":{"name":"\#(name)","plan":"p","plate":"p.jpg","#
                + #""drawing":{"light":"\#(name)-l","dark":"\#(name)-d"}}},"seat":"bren","seq":1}"#,
            #"{"message":{"type":"ask","id":"a1","prompt":{"kind":"explore"}},"seat":"bren"}"#,
        ]
        if over { lines.append(#"{"event":{"kind":"end","text":"The adventure is over."},"seat":"bren","seq":2}"#) }
        let actions = try Tape.read(Data(lines.joined(separator: "\n").utf8)).map(Action.init)
        return Screen(actions.reduce(PageView()) { $0.reduce($1) })
    }

    private func shelf(_ store: SecretStore? = nil) -> Shelf {
        Shelf(store: store ?? self.store, folder: folder)
    }

    /// Waits until the shelf has settled on `done`: its pictures come beside the screens.
    private func settles(_ done: () -> Bool) async -> Bool {
        for _ in 0..<400 where !done() { try? await Task.sleep(for: .milliseconds(5)) }
        return done()
    }

    @Test func aTableBecomesAStoryWithItsPicturesAndItsWayBack() async throws {
        let (shelf, art, link) = (shelf(), Art(), try link("a"))
        shelf.sat(at: link)
        #expect(shelf.lastTable == link)
        shelf.tell(try screen("mill"), from: link, art: art)
        #expect(shelf.list.stories.map(\.id) == ["mill"])
        #expect(shelf.link(of: "mill") == link && shelf.lastTable == nil)
        #expect(await settles { shelf.pictures == 2 })
        #expect(folder.picture(.light, of: "mill") == Data("yard-l".utf8) && folder.has(.face, of: "mill"))
        let again = self.shelf()
        #expect(again.list == shelf.list && again.link(of: "mill") == link, "the next launch finds it")
    }

    /// The seat token and the relay's pass are in the Keychain only.
    @Test func noFileHoldsAnythingOfTheLink() async throws {
        let (shelf, art) = (shelf(), Art())
        shelf.tell(try screen("mill"), from: try link("c"), art: art)
        #expect(await settles { shelf.pictures == 2 })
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
        for _ in 0..<50 {
            shelf.tell(try screen("mill"), from: link, art: art)
            try await Task.sleep(for: .milliseconds(2))
        }
        #expect(art.asked == ["yard-l", "face bren"])
        shelf.tell(try screen("mill", at: "cellar"), from: link, art: art)
        #expect(await settles { art.asked.count == 4 }, "another place is asked for at once")
    }

    @Test func anotherPlaceTakesTheOldDrawingAway() async throws {
        let (shelf, art, link) = (shelf(), Art(), try link("a"))
        shelf.tell(try screen("mill"), from: link, art: art)
        #expect(await settles { shelf.pictures == 2 })
        shelf.tell(try screen("mill", at: "cellar"), from: link, art: art)
        #expect(!folder.has(.light, of: "mill"))
        #expect(await settles { folder.picture(.dark, of: "mill") == Data("cellar-d".utf8) })
    }

    @Test func aStoryTakenOffWhileItsPicturesComeKeepsNone() async throws {
        let (shelf, art) = (shelf(), Art(after: .milliseconds(50)))
        shelf.tell(try screen("mill"), from: try link("a"), art: art)
        #expect(await settles { !art.asked.isEmpty })
        shelf.remove("mill")
        #expect(await settles { art.asked.contains("face bren") })
        try await Task.sleep(for: .milliseconds(100))
        #expect(shelf.list.stories.isEmpty && store.get(.stories) == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: place.path) == ["stories.json"])
    }

    /// An app closed before the ending was read finds the story again; leaving the table lets it go.
    @Test func aStoryThatIsOverGoesWhenThePlayerLeaves() throws {
        let (shelf, art, link) = (shelf(), Art(), try link("a"))
        shelf.tell(try screen("mill"), from: link, art: art)
        let ending = try screen("mill", over: true)
        shelf.tell(ending, from: link, art: art)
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
        shelf.tell(try screen("mill"), from: try link("a"), art: art)
        shelf.tell(try screen("wend"), from: try link("b"), art: art)
        shelf.tell(try screen("mill.2"), from: try link("a", port: 7_001), art: art)
        #expect(shelf.list.stories.map(\.id) == ["mill.2", "wend"], "opened again under another run")
        #expect(shelf.link(of: "mill") == nil)
    }

    /// Another table that says it plays a story this phone has does not become the way back to it.
    @Test func aStoryKeepsItsWayBackFromAnotherTable() throws {
        let (shelf, art, mine, other) = (shelf(), Art(), try link("a"), try link("b"))
        shelf.tell(try screen("mill"), from: mine, art: art)
        shelf.sat(at: other)
        shelf.tell(try screen("mill", at: "cellar"), from: other, art: art)
        #expect(shelf.link(of: "mill") == mine && shelf.list.stories.first?.place == "yard")
        #expect(shelf.lastTable == other)
    }

    /// Nothing is said to be kept until it is: the last table stays the way back.
    @Test func aRefusalKeepsTheLastTable() throws {
        let (art, link) = (Art(), try link("a"))
        let keychain = Refusing()
        let first = shelf(keychain)
        first.sat(at: link)
        keychain.refuses = true
        first.tell(try screen("mill"), from: link, art: art)
        #expect(first.list.stories.isEmpty && first.lastTable == link)
        keychain.refuses = false
        first.tell(try screen("mill"), from: link, art: art)
        #expect(first.list.stories.count == 1 && first.lastTable == nil, "the next screen tries again")

        // A file where the folder should be: the disk refuses.
        let blocked = place.appendingPathComponent("blocked")
        try Data().write(to: blocked)
        let second = Shelf(store: MemoryStore(), folder: StoryFolder(blocked))
        second.sat(at: link)
        second.tell(try screen("mill"), from: link, art: art)
        #expect(second.list.stories.isEmpty && second.lastTable == link)
    }

    @Test func aStoryAndItsLinkComeTogetherOrNotAtAll() throws {
        let (shelf, art) = (shelf(), Art())
        shelf.tell(try screen("mill"), from: try link("a"), art: art)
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
private final class Art: StoryArt, @unchecked Sendable {
    private let lock = NSLock()
    private let serves: [String]?
    private let after: Duration
    private var paths: [String] = []
    var asked: [String] { lock.withLock { paths } }

    init(serves: [String]? = nil, after: Duration = .zero) { (self.serves, self.after) = (serves, after) }

    func data(_ path: String) async throws -> Data {
        lock.withLock { paths.append(path) }
        if after > .zero { try? await Task.sleep(for: after) }
        guard serves?.contains(path) ?? true else { throw CancellationError() }
        return Data(path.utf8)
    }

    func face(of hero: String) async -> Data? { try? await data("face \(hero)") }
}

private final class Refusing: SecretStore, @unchecked Sendable {
    private let store = MemoryStore()
    var refuses = false

    func get(_ key: SecretKey) -> String? { store.get(key) }
    func set(_ key: SecretKey, _ value: String?) throws {
        if refuses { throw CancellationError() }
        try store.set(key, value)
    }
}
