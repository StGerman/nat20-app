import Foundation
import Screen
import Seat

/// What the phone keeps of a table it sat at (nat20-table `docs/design/your-stories-design.md` §4): the
/// name of the story, who the player is in it, the last place this seat was told of, and when. The table
/// waits for the phone, so this is still true when the player comes back. Never the table's link, and
/// never a scene's number or anything else the player's screen did not hold (spec Y2).
public struct Story: Equatable, Sendable, Codable, Identifiable {
    /// A place's drawing, as art paths on the table, one for each appearance.
    public struct Drawing: Equatable, Sendable, Codable {
        public let light: String
        public let dark: String

        public init(light: String, dark: String) {
            (self.light, self.dark) = (light, dark)
        }
    }

    /// The run's id.
    public let id: String
    /// Empty for a story that has no name.
    public let title: String
    /// The hero's handle, which names their face on the table, and the name the player reads.
    public let hero: String
    public let heroName: String
    public let place: String
    public let drawing: Drawing?
    public let played: Date

    public init(id: String, title: String, hero: String, heroName: String, place: String, drawing: Drawing?, played: Date) {
        (self.id, self.title, self.hero, self.heroName) = (id, title, hero, heroName)
        (self.place, self.drawing, self.played) = (place, drawing, played)
    }

    /// The story `screen` shows, at `now`. Nil while the table has not said where the player is, for a visit
    /// to the arrivals book, which is no story (§5), and for a story that is over.
    public init?(_ screen: Screen, now: Date) {
        guard let hello = screen.view.hello?.hello, screen.view.refused == nil, screen.book == nil, !screen.isOver,
            let place = screen.chrome.place, let name = place["name"]?.string, !name.isEmpty
        else { return nil }
        let drawing = place["drawing"].flatMap { drawing -> Drawing? in
            guard let light = drawing["light"]?.string, let dark = drawing["dark"]?.string else { return nil }
            return Drawing(light: light, dark: dark)
        }
        self.init(
            id: hello.run, title: hello.title, hero: hello.handle,
            heroName: screen.chrome.me?.name ?? hello.names?[hello.handle] ?? hello.handle, place: name, drawing: drawing, played: now)
    }

    /// Whether `other` would say the same to the player: all of it but the minute.
    func says(_ other: Story) -> Bool {
        (id, title, hero, heroName, place) == (other.id, other.title, other.hero, other.heroName, other.place) && drawing == other.drawing
    }
}

extension Screen {
    /// The table said its last word, and nothing is left to come back to: not so for a game that only
    /// stopped, at the plan's limit say, nor for one that another adventure follows at the same table.
    public var isOver: Bool {
        guard view.follows == nil else { return false }
        if case .ended(_, let left) = view.dock { return left != .waits }
        return false
    }
}

/// The player's stories, the one played last first (Y1). The order is the one they were kept in, not their
/// times: a phone's clock may have been wrong and then put right.
public struct StoryList: Equatable, Sendable, Codable {
    public private(set) var stories: [Story]

    public init(_ stories: [Story] = []) {
        self.stories = stories
    }

    /// A story that can't be read is left out, and the others stay.
    public init(from decoder: any Decoder) throws {
        struct Kept: Decodable {
            let story: Story?
            init(from decoder: any Decoder) { story = try? Story(from: decoder) }
        }
        let list = try decoder.container(keyedBy: CodingKeys.self)
        stories = try list.decode([Kept].self, forKey: .stories).compactMap(\.story)
    }

    /// How old the time of a story may get before the same words are worth keeping again.
    private static let minute: TimeInterval = 60

    /// Keeps `story` in place of what was known of it. False when that says nothing new.
    @discardableResult
    public mutating func keep(_ story: Story) -> Bool {
        if let first = stories.first, first.says(story), abs(story.played.timeIntervalSince(first.played)) < Self.minute { return false }
        stories = [story] + stories.filter { $0.id != story.id }
        return true
    }

    public mutating func remove(_ id: Story.ID) {
        stories.removeAll { $0.id == id }
    }
}
