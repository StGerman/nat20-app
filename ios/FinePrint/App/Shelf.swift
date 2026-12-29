import ArtCache
import CoreGraphics
import Foundation
import Screen
import SignIn
import Stories
import TableLink
import TableUI

/// The stories this phone sat at (nat20-table `docs/design/your-stories-design.md` §4): it writes down what
/// the table's screen says while the player is there, so the list is here when the table is not. The links
/// stay in the Keychain (L8); the list and its pictures are files.
@MainActor @Observable
final class Shelf {
    private(set) var list: StoryList
    /// Counts the pictures kept, so a view that shows one looks again.
    private(set) var pictures = 0
    /// The last table's link, in the Keychain with its tokens (system design §9), while the table is no
    /// story yet: from the first place it names, it is on the list.
    private(set) var lastTable: TableLink?
    private let folder: StoryFolder
    private let store: SecretStore
    private var links: [Story.ID: String]
    /// The pictures on their way, over the table that is open now.
    private var fetching: (run: Story.ID, art: ArtCache, task: Task<Void, Never>)?

    init(store: SecretStore, folder: StoryFolder = Hooks.stories()) {
        (self.store, self.folder) = (store, folder)
        let links = Self.links(in: store)
        self.links = links
        // A phone set up from a backup has the list and not the Keychain: a story with no way back is no story.
        list = StoryList(folder.list().stories.filter { links[$0.id] != nil })
        lastTable = store.get(.lastTable).flatMap(TableLink.init)
    }

    func link(of id: Story.ID) -> TableLink? { links[id].flatMap(TableLink.init) }

    /// The player sits down at `link`: the way back to it until it is a story.
    func sat(at link: TableLink) { last(link) }

    private func last(_ link: TableLink?) {
        try? store.set(.lastTable, link?.text)
        lastTable = link
    }

    /// Writes down what the table at `link` shows, and lets go of a story that is over.
    func tell(_ screen: Screen, from link: TableLink, art: ArtCache) {
        if screen.isOver, let run = screen.view.hello?.hello.run {
            remove(run)
        } else {
            guard let story = Story(screen, now: .now), keep(link, of: story.id), keep(story) else { return }
            // One table is one story: a table that opened again under another run's id takes its place.
            for id in links.keys where id != story.id && self.link(of: id)?.seatToken == link.seatToken { remove(id) }
            fetch(story, art)
        }
        // A story from here on, or one that is over: the last table is not needed beside it.
        if lastTable == link { last(nil) }
    }

    /// False when the disk refused: the list stays as it was, and the next screen tries again.
    private func keep(_ story: Story) -> Bool {
        let before = list.stories.first { $0.id == story.id }
        var next = list
        guard next.keep(story) else { return true }
        do { try folder.keep(next) } catch { return false }
        list = next
        // The pictures are of another place than the words now: none are better than the wrong ones.
        if let before, before.drawing != story.drawing {
            for picture in [StoryFolder.Picture.light, .dark] { folder.drop(picture, of: story.id) }
            pictures += 1
        }
        return true
    }

    /// The player took it off, or it is over: the list, its pictures and its link go.
    func remove(_ id: Story.ID) {
        guard links[id] != nil || list.stories.contains(where: { $0.id == id }) else { return }
        list.remove(id)
        links[id] = nil
        try? folder.keep(list)
        folder.drop(of: id)
        try? store.set(.stories, Self.text(links))
    }

    /// The table of these pictures was closed: what is on its way over it stops.
    func letGo(of art: ArtCache) {
        guard let fetching, fetching.art === art else { return }
        fetching.task.cancel()
        self.fetching = nil
    }

    /// Read and made small away from the main thread: a drawing is up to 8 MB.
    func picture(_ picture: StoryFolder.Picture, of id: Story.ID, pixels: Int) async -> CGImage? {
        let folder = folder
        return await Task.detached {
            folder.picture(picture, of: id).flatMap { try? ArtCache.downsample($0, pixels: pixels) }
        }.value
    }

    /// The link first: a story with no way back never comes on the list.
    private func keep(_ link: TableLink, of id: Story.ID) -> Bool {
        guard links[id] != link.text else { return true }
        var links = links
        links[id] = link.text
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
        let faceless = !folder.has(.face, of: id)
        guard faceless || missing(id) != nil, fetching?.run != id || fetching?.art !== art else { return }
        fetching?.task.cancel()
        let task = Task {
            // The player may have walked on meanwhile: only the drawing of the place they are at now is kept.
            while let drawing = missing(id), let both = await Self.both(drawing, art), !Task.isCancelled {
                guard missing(id) == drawing else { continue }
                keep(both, of: id)
                break
            }
            if faceless, !Task.isCancelled, let face = await art.face(of: story.hero) { keep([.face: face], of: id) }
            if !Task.isCancelled { fetching = nil }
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

    /// A story taken off while its pictures were on their way keeps none.
    private func keep(_ found: [StoryFolder.Picture: Data], of id: Story.ID) {
        guard links[id] != nil else { return }
        for (picture, data) in found { try? folder.keep(data, as: picture, of: id) }
        pictures += 1
    }

    private static func links(in store: SecretStore) -> [Story.ID: String] {
        guard let kept = store.get(.stories) else { return [:] }
        return (try? JSONDecoder().decode([Story.ID: String].self, from: Data(kept.utf8))) ?? [:]
    }

    private static func text(_ links: [Story.ID: String]) -> String? {
        guard !links.isEmpty, let data = try? JSONEncoder().encode(links) else { return nil }
        return String(bytes: data, encoding: .utf8)
    }
}
