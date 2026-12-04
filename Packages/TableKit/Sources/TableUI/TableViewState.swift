import Observation
import Screen
import Seat

/// What is about this screen and not about the game (system design §4.3): the page shown, the words
/// typed and not sent, the rolls the die has shown, the open sheet. Never in `Screen`; lost on a kill.
@MainActor @Observable
public final class TableViewState {
    public enum Page: Hashable, Sendable, CaseIterable {
        case story, place, map, people
    }

    /// What is laid over the table.
    public enum Overlay: Identifiable, Equatable {
        case hero
        case roll(String)
        case moves

        public var id: String {
            switch self {
            case .hero: "hero"
            case .roll(let id): "roll \(id)"
            case .moves: "moves"
            }
        }
    }

    public var page: Page = .story {
        didSet {
            if page == .story { storyDot = false }
            if page == .map { mapSeen = true }
        }
    }
    public var typed = ""
    public var overlay: Overlay?
    /// A question opened while the player was on another page (spec F3).
    public var storyDot = false
    /// The map was opened once in this game (spec F3, P3): kept by the store under the run.
    public var mapSeen: Bool
    /// The open ask the player last saw, so the dot and the haptic mark a new one only.
    var seenAsk: String?

    public init(mapSeen: Bool = false) {
        self.mapSeen = mapSeen
    }

    /// A new question is open: a dot on Story when the player is elsewhere. True when it is new.
    @discardableResult
    public func asked(_ id: String?) -> Bool {
        guard let id, id != seenAsk else {
            if id == nil { seenAsk = nil }
            return false
        }
        seenAsk = id
        if page != .story { storyDot = true }
        return true
    }
}

/// What the player does at the table: each one goes to the store, never to the socket directly.
public struct TableActions {
    public var send: (Intent) -> Void
    public var leave: () -> Void
    public var settings: () -> Void
    /// The developer's capsule under Settings, only while developer mode is on (spec D2).
    public var developer: (() -> Void)?
    /// The stage has shown the player's own roll.
    public var settle: () -> Void

    public init(
        send: @escaping (Intent) -> Void, leave: @escaping () -> Void, settings: @escaping () -> Void, developer: (() -> Void)?,
        settle: @escaping () -> Void
    ) {
        (self.send, self.leave, self.settings, self.developer, self.settle) = (send, leave, settings, developer, settle)
    }
}
