import Foundation

/// What the New story page offers, and what is picked on it (nat20-table `docs/design/your-stories-design.md` §5): which
/// story, and who the player is in it.
public struct NewStory: Equatable, Sendable {
    /// Who the player may be.
    public enum Who: Hashable, Sendable {
        /// The hero the story has of its own.
        case theirs(Lobby.OfferedHero)
        /// One the player made.
        case own(Lobby.OwnHero)
        /// One the player makes now, in the arrivals book.
        case new
    }

    public let adventures: [Lobby.Offer]
    public let heroes: [Lobby.OwnHero]
    public private(set) var adventure: Lobby.Offer?
    /// What the player picked; it gives way where the story can't have it.
    private var picked: Who?

    public init(adventures: [Lobby.Offer], heroes: [Lobby.OwnHero]) {
        (self.adventures, self.heroes) = (adventures, heroes)
        adventure = adventures.first
    }

    /// The page with what the lobby says now: the story picked stays, and a hero made since is who the player is.
    public func renewed(adventures: [Lobby.Offer], heroes: [Lobby.OwnHero]) -> NewStory {
        var next = NewStory(adventures: adventures, heroes: heroes)
        if let same = adventures.first(where: { $0.id == adventure?.id }) { next.adventure = same }
        let known = Set(self.heroes.map(\.id))
        if let made = heroes.first(where: { !known.contains($0.id) }) {
            next.picked = .own(made)
        } else {
            next.picked = next.offered.first { $0 == picked }
        }
        return next
    }

    /// The story's own hero first, then the player's, then a new one.
    public var offered: [Who] { (adventure?.hero.map { [Who.theirs($0)] } ?? []) + heroes.map(Who.own) + [.new] }

    /// Whether `who` may play the story that is picked: a hero is in one story at a time, and a story that is
    /// the beginning of a road, with no hero of its own, is not for one who has travelled.
    public func mayPlay(_ who: Who) -> Bool {
        guard case .own(let hero) = who else { return true }
        return hero.story == nil && (!hero.travelled || adventure?.hero != nil)
    }

    public var who: Who {
        if let picked, offered.contains(picked), mayPlay(picked) { return picked }
        return offered.first(where: mayPlay) ?? .new
    }

    public mutating func pick(_ adventure: Lobby.Offer) { self.adventure = adventure }

    public mutating func pick(_ who: Who) { if mayPlay(who) { picked = who } }

    /// What to ask the lobby for; nil while it offers no story. Sent again with the same `request`, it gives the same story.
    public func asking(in language: Lobby.Language, request: String) -> Lobby.OpenStory? {
        guard let adventure else { return nil }
        switch who {
        case .new: return .arrivals(.init(language: language))
        case .theirs: return .new(.init(adventure: adventure.id, language: language, request: request))
        case .own(let hero): return .new(.init(adventure: adventure.id, hero: hero.id, language: language, request: request))
        }
    }
}

extension Lobby.OfferedHero: Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension Lobby.OwnHero: Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
