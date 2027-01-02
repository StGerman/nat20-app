import Cloud
import Foundation
import Stories
import TableLink

extension TableStore {
    /// The lobby's id of the story at this table.
    var story: Story.ID? {
        if case .story(let id) = cloud { return id }
        return nil
    }

    /// What the lobby is asked for to have this table again; nil for one on a Mac.
    var asking: Lobby.OpenStory? {
        switch cloud {
        case .story(let id): .continue(.init(story: id))
        case .book: .arrivals(.init(language: Preferences.languageOfStories))
        case nil: nil
        }
    }

    /// The table the lobby opened.
    convenience init(_ opened: Lobby.StoryOpened, account: Account, shelf: Shelf) throws {
        guard let link = TableLink(opened.link) else { throw LobbyFailure.unreadable(status: 200) }
        self.init(link: link, cloud: opened.story.map(InCloud.story) ?? .book, account: account, shelf: shelf)
    }
}

extension Story {
    /// A story as the lobby tells of it: it has no picture, and no handle for the hero's face.
    init(_ told: Lobby.StoryInfo) {
        let played = (try? Date(told.lastPlayed, strategy: .iso8601)) ?? .distantPast
        self.init(
            id: told.id, title: told.title, hero: "", heroName: told.hero, place: told.place ?? "", drawing: nil, played: played,
            cloud: true)
    }
}
