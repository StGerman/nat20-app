import Foundation
import Observation
import Screen
import SignIn
import TableLink

/// The pictures of the table a story is played at, for the phone to keep.
public protocol StoryArt: AnyObject, Sendable {
    func data(_ path: String) async throws -> Data
    /// The hero's face; nil when the table has none.
    func face(of hero: String) async -> Data?
}

/// The stories this phone sat at (nat20-table `docs/design/your-stories-design.md` §4): it writes down what
/// the table's screen says while the player is there, so the list is here when the table is not. The links
/// stay in the Keychain (spec Y2); the list and its pictures are files.
@MainActor @Observable
public final class Shelf {
    public private(set) var list: StoryList
    /// Counts the pictures kept, so a view that shows one looks again.
    public private(set) var pictures = 0
    /// The last table's link, in the Keychain with its tokens (system design §9), while the table is no
    /// story yet: from the first place it names, it is on the list.
    public private(set) var lastTable: TableLink?
    public let folder: StoryFolder
    private let store: SecretStore
    private var links: [Story.ID: TableLink]
    /// The pictures on their way, over the table that is open now.
    private var fetching: (run: Story.ID, art: StoryArt, task: Task<Void, Never>)?
    /// The table is told from many times a second: until then this story's pictures are not looked for again,
    /// as they are all here or the table has none.
    private var looked: (run: Story.ID, until: ContinuousClock.Instant)?
    private let refusalHeld: Duration

    /// `refusalHeld` is how long a table that has no picture is not asked again.
    public init(store: SecretStore, folder: StoryFolder, refusalHeld: Duration = .seconds(30)) {
        (self.store, self.folder, self.refusalHeld) = (store, folder, refusalHeld)
        let (kept, links) = (folder.list(), Self.links(in: store))
        // A phone set up from a backup has the list and not the Keychain: a story with no way back is no story.
        let list = StoryList((kept?.stories ?? []).filter { links[$0.id] != nil })
        self.list = list
        self.links = links.filter { id, _ in list.stories.contains { $0.id == id } }
        lastTable = store.get(.lastTable).flatMap(TableLink.init)
        // The Keychain outlives the app: a link no story leads to, after a new install, is not kept. A list
        // that is there and can't be read says nothing about its links.
        if kept != nil, self.links.count < links.count { try? store.set(.stories, Self.text(self.links)) }
    }

    public func link(of id: Story.ID) -> TableLink? { links[id] }

    /// The player sits down at `link`: the way back to it until it is a story.
    public func sat(at link: TableLink) { last(link) }

    private func last(_ link: TableLink?) {
        try? store.set(.lastTable, link?.text)
        lastTable = link
    }

    /// Writes down what the table at `link` shows. A story that is over stays as it was, so an app closed
    /// before the ending was read still finds it; it goes when the player leaves the table.
    public func tell(_ screen: Screen, from link: TableLink, art: StoryArt, now: Date = .now) {
        guard let story = Story(screen, now: now), keep(link, of: story.id) else { return }
        var next = list
        if next.keep(story) {
            guard keep(next, with: story) else { return }
            // One table is one story: a table that opened again under another run's id takes its place.
            for (id, other) in links where id != story.id && other.seatToken == link.seatToken { remove(id) }
        }
        fetch(story, art)
        // A story from here on: the last table is not needed beside it.
        if lastTable == link { last(nil) }
    }

    /// The player left the table at `link`, which showed `screen` last: a story that is over leaves the list (Y2).
    public func left(_ screen: Screen?, at link: TableLink) {
        guard let screen, screen.isOver else { return }
        if let run = screen.view.hello?.hello.run, links[run]?.seatToken == link.seatToken { remove(run) }
        if lastTable == link { last(nil) }
    }

    /// False when the disk refused: the list stays as it was, and the next screen tries again.
    private func keep(_ next: StoryList, with story: Story) -> Bool {
        do { try folder.keep(next) } catch { return false }
        let before = list.stories.first { $0.id == story.id }
        list = next
        // The pictures are of another place than the words now: none are better than the wrong ones.
        if let before, before.drawing != story.drawing {
            for picture in [StoryFolder.Picture.light, .dark] { folder.drop(picture, of: story.id) }
            pictures += 1
            looked = nil
        }
        return true
    }

    /// The player took it off, or it is over: the list, its pictures and its link go.
    public func remove(_ id: Story.ID) {
        guard links[id] != nil else { return }
        list.remove(id)
        links[id] = nil
        try? folder.keep(list)
        folder.drop(of: id)
        try? store.set(.stories, Self.text(links))
    }

    /// The table of these pictures was closed: what is on its way over it stops.
    public func letGo(of art: StoryArt) {
        guard let fetching, fetching.art === art else { return }
        fetching.task.cancel()
        self.fetching = nil
    }

    /// The link first: a story with no way back never comes on the list. False when the Keychain refused, and
    /// for another table that says it plays a story this phone already has: that one keeps its way back.
    private func keep(_ link: TableLink, of id: Story.ID) -> Bool {
        if let kept = links[id] {
            if kept == link { return true }
            guard kept.seatToken == link.seatToken else { return false }
        }
        var links = links
        links[id] = link
        do {
            try store.set(.stories, Self.text(links))
            self.links = links
            return true
        } catch {
            return false
        }
    }

    /// The hero's face and the place's two drawings, those the phone does not have yet.
    private func fetch(_ story: Story, _ art: StoryArt) {
        let id = story.id
        if let looked, looked.run == id, ContinuousClock.now < looked.until { return }
        guard fetching?.run != id || fetching?.art !== art else { return }
        let faceless = !folder.has(.face, of: id)
        guard faceless || missing(id) != nil else { return looked = (id, .now + .seconds(3_600)) }
        fetching?.task.cancel()
        let task = Task {
            // The player may have walked on meanwhile: only the drawing of the place they are at now is kept.
            while let drawing = missing(id), let both = await Self.both(drawing, art), !Task.isCancelled {
                guard missing(id) == drawing else { continue }
                keep(both, of: id)
                break
            }
            if faceless, !Task.isCancelled, let face = await art.face(of: story.hero) { keep([.face: face], of: id) }
            guard !Task.isCancelled else { return }
            fetching = nil
            looked = (id, .now + refusalHeld)
        }
        fetching = (id, art, task)
    }

    /// The drawing of the story's place, when the phone does not have it.
    private func missing(_ id: Story.ID) -> Story.Drawing? {
        guard let drawing = list.stories.first(where: { $0.id == id })?.drawing else { return nil }
        return folder.has(.light, of: id) && folder.has(.dark, of: id) ? nil : drawing
    }

    private static func both(_ drawing: Story.Drawing, _ art: StoryArt) async -> [StoryFolder.Picture: Data]? {
        guard let light = try? await art.data(drawing.light), let dark = try? await art.data(drawing.dark) else { return nil }
        return [.light: light, .dark: dark]
    }

    /// A story taken off while its pictures were on their way keeps none.
    private func keep(_ found: [StoryFolder.Picture: Data], of id: Story.ID) {
        guard links[id] != nil else { return }
        for (picture, data) in found { try? folder.keep(data, as: picture, of: id) }
        pictures += 1
    }

    private static func links(in store: SecretStore) -> [Story.ID: TableLink] {
        guard let kept = store.get(.stories) else { return [:] }
        return ((try? JSONDecoder().decode([Story.ID: String].self, from: Data(kept.utf8))) ?? [:]).compactMapValues(TableLink.init)
    }

    private static func text(_ links: [Story.ID: TableLink]) -> String? {
        guard !links.isEmpty, let data = try? JSONEncoder().encode(links.mapValues(\.text)) else { return nil }
        return String(bytes: data, encoding: .utf8)
    }
}
