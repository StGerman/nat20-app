import ArtCache
import Foundation
import Observation
import Screen
import SignIn
import TableLink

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
    private(set) var fetching: (run: Story.ID, art: ArtCache, task: Task<Void, Never>)?
    /// The table is told from many times a second: until then this story's pictures are not looked for again,
    /// as they are all here or the table has none.
    private var looked: (run: Story.ID, until: ContinuousClock.Instant)?

    public init(store: SecretStore, folder: StoryFolder) {
        (self.store, self.folder) = (store, folder)
        let (kept, links) = (folder.list(), Self.links(in: store))
        // A phone set up from a backup has the list and not the Keychain: a story with no way back is no story.
        // The lobby gives the way to a cloud story.
        let list = StoryList((kept?.stories ?? []).filter { $0.cloud || links[$0.id] != nil })
        self.list = list
        self.links = links.filter { id, _ in list.stories.contains { $0.id == id } }
        lastTable = store.get(.lastTable).flatMap(TableLink.init)
        // The Keychain outlives the app: a link no story leads to, after a new install, is not kept. A list
        // that is there and can't be read says nothing about its links.
        if kept != nil, self.links.count < links.count { try? store.set(.stories, Self.text(self.links)) }
    }

    public func link(of id: Story.ID) -> TableLink? { links[id] }

    /// The story kept for the table at `link`, if it is one yet.
    public func story(at link: TableLink) -> Story.ID? { links.first { $0.value.seatToken == link.seatToken }?.key }

    /// The player sits down at `link`: the way back to it until it is a story.
    public func sat(at link: TableLink) { last(link) }

    private func last(_ link: TableLink?) {
        try? store.set(.lastTable, link?.text)
        lastTable = link
    }

    /// Writes down what the table at `link` shows; `cloud` is the lobby's id of a story in the cloud, whose link is
    /// good for one opening and is not kept. A story that is over stays as it was, so an app closed before the ending
    /// was read still finds it; it goes when the player leaves the table.
    public func tell(_ screen: Screen, from link: TableLink, cloud: Story.ID? = nil, art: ArtCache) {
        guard let story = Story(screen, now: .now, cloud: cloud), cloud != nil || keep(link, of: story.id) else { return }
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
    public func left(_ screen: Screen?, at link: TableLink, cloud: Story.ID? = nil) {
        guard let screen, screen.isOver else { return }
        if let cloud { return remove(cloud) }
        // By its link: a story that can't be opened any more says so under another run's id.
        for (id, other) in links where other.seatToken == link.seatToken { remove(id) }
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
        guard list.stories.contains(where: { $0.id == id }) || links[id] != nil else { return }
        list.remove(id)
        links[id] = nil
        // Sat at again, it looks for its pictures anew, and nothing on its way for the old one is kept.
        if fetching?.run == id { stopFetching() }
        if looked?.run == id { looked = nil }
        try? folder.keep(list)
        folder.drop(of: id)
        try? store.set(.stories, Self.text(links))
    }

    /// The cloud stories as the lobby has them (`StoryList.agree`); none of them once the account is gone.
    public func agree(with cloud: [Story]) {
        var next = list
        next.agree(with: cloud)
        guard next != list, (try? folder.keep(next)) != nil else { return }
        let drawn = Dictionary(uniqueKeysWithValues: next.stories.map { ($0.id, $0.drawing) })
        for story in list.stories where story.cloud {
            guard let drawing = drawn[story.id] else {
                folder.drop(of: story.id)
                continue
            }
            // It went on elsewhere: the pictures here are of a place it has left.
            if drawing != story.drawing { for picture in [StoryFolder.Picture.light, .dark] { folder.drop(picture, of: story.id) } }
        }
        list = next
        pictures += 1
    }

    /// The table of these pictures was closed: what is on its way over it stops.
    public func letGo(of art: ArtCache) {
        if fetching?.art === art { stopFetching() }
    }

    private func stopFetching() {
        fetching?.task.cancel()
        fetching = nil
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
    private func fetch(_ story: Story, _ art: ArtCache) {
        let id = story.id
        if let looked, looked.run == id, ContinuousClock.now < looked.until { return }
        guard fetching?.run != id || fetching?.art !== art else { return }
        let faceless = !folder.has(.face, of: id)
        guard faceless || missing(id) != nil else { return looked = (id, .now + .seconds(3_600)) }
        fetching?.task.cancel()
        let task = Task {
            if faceless, let face = try? await art.data("portraits/\(story.hero).jpg"), !Task.isCancelled {
                keep([.face: face], of: id)
            }
            // The drawings last: the player may walk on meanwhile, and only the place they are at now counts.
            while !Task.isCancelled, let drawing = missing(id) {
                let both = await Self.both(drawing, art)
                guard !Task.isCancelled, missing(id) == drawing else { continue }
                if let both { keep(both, of: id) }
                break
            }
            guard !Task.isCancelled else { return }
            fetching = nil
            looked = (id, .now + .seconds(30))
        }
        fetching = (id, art, task)
    }

    /// The drawing of the story's place, when the phone does not have it.
    private func missing(_ id: Story.ID) -> Story.Drawing? {
        guard let drawing = list.stories.first(where: { $0.id == id })?.drawing else { return nil }
        return folder.has(.light, of: id) && folder.has(.dark, of: id) ? nil : drawing
    }

    private static func both(_ drawing: Story.Drawing, _ art: ArtCache) async -> [StoryFolder.Picture: Data]? {
        guard let light = try? await art.data(drawing.light), let dark = try? await art.data(drawing.dark) else { return nil }
        return [.light: light, .dark: dark]
    }

    private func keep(_ found: [StoryFolder.Picture: Data], of id: Story.ID) {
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
