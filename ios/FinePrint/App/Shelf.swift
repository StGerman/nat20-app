import ArtCache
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
    private let folder: StoryFolder
    private let store: SecretStore
    private var links: [Story.ID: String]
    /// The drawing each story's kept pictures are of, for those looked at since the launch.
    private var drawn: [Story.ID: Story.Drawing] = [:]
    private var fetching: Set<Story.ID> = []

    init(store: SecretStore, folder: StoryFolder = Hooks.stories()) {
        (self.store, self.folder) = (store, folder)
        let links = Self.links(in: store)
        self.links = links
        // A phone set up from a backup has the list and not the Keychain: a story with no way back is no story.
        list = StoryList(folder.list().stories.filter { links[$0.id] != nil })
    }

    func link(of id: Story.ID) -> TableLink? { links[id].flatMap(TableLink.init) }

    /// Writes down what the table at `link` shows, and lets go of a story that is over. True when the story
    /// is on the list now.
    @discardableResult
    func tell(_ screen: Screen, from link: TableLink, art: ArtCache) -> Bool {
        guard let story = Story(screen, now: .now) else {
            if screen.isOver, let run = screen.view.hello?.hello.run { remove(run) }
            return false
        }
        guard keep(link, of: story.id) else { return false }
        var next = list
        guard next.keep(story) else { return true }
        // A disk that refused leaves the list as it was: the next screen tries again.
        do { try folder.keep(next) } catch { return false }
        list = next
        fetch(story, art)
        return true
    }

    /// The player took it off, or it is over: the list, its pictures and its link go.
    func remove(_ id: Story.ID) {
        guard links[id] != nil || list.stories.contains(where: { $0.id == id }) else { return }
        list.remove(id)
        links[id] = nil
        drawn[id] = nil
        try? folder.keep(list)
        folder.drop(of: id)
        try? store.set(.stories, Self.text(links))
    }

    func picture(_ picture: StoryFolder.Picture, of id: Story.ID) -> Data? { folder.picture(picture, of: id) }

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

    /// The hero's face once, and the place's two drawings whenever the place is another.
    private func fetch(_ story: Story, _ art: ArtCache) {
        let id = story.id
        if story.drawing == nil, folder.picture(.light, of: id) != nil {
            for picture in [StoryFolder.Picture.light, .dark] { folder.drop(picture, of: id) }
            drawn[id] = nil
            pictures += 1
        }
        let faceless = folder.picture(.face, of: id) == nil
        guard faceless || missing(id) != nil, !fetching.contains(id) else { return }
        fetching.insert(id)
        Task {
            defer { fetching.remove(id) }
            // The player may have walked on meanwhile: only the drawing of the place they are at now is kept.
            while let drawing = missing(id), let both = await Self.both(drawing, art) {
                guard missing(id) == drawing else { continue }
                drawn[id] = drawing
                keep(both, of: id)
            }
            if faceless, let face = await art.face(of: story.hero) { keep([.face: face], of: id) }
        }
    }

    /// The drawing of the story's place, when the pictures kept are not of it.
    private func missing(_ id: Story.ID) -> Story.Drawing? {
        guard let drawing = list.stories.first(where: { $0.id == id })?.drawing else { return nil }
        return drawn[id] == drawing ? nil : drawing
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
