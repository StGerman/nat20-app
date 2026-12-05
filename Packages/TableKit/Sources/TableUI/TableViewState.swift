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
        case person(String)

        public var id: String {
            switch self {
            case .hero: "hero"
            case .roll(let id): "roll \(id)"
            case .moves: "moves"
            case .person(let id): "person \(id)"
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
    /// The ask the player last saw, kept after it closes: a refused answer reopens the same ask, which is not new.
    /// The ask «Лист» last asked a fresh sheet at, so it asks once per question.
    var sheetAsked: String?
    var seenAsk: String?
    /// Counts the questions that opened for the player: the app vibrates once for each (spec §5.4).
    public private(set) var questions = 0

    public init(mapSeen: Bool = false) {
        self.mapSeen = mapSeen
    }

    /// A new question is open: a dot on Story when the player is elsewhere. True when it is new.
    @discardableResult
    public func asked(_ id: String?) -> Bool {
        guard let id, id != seenAsk else { return false }
        seenAsk = id
        questions += 1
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
    /// The stage has shown the player's own roll, by its id.
    public var settle: (String) -> Void

    public init(
        send: @escaping (Intent) -> Void, leave: @escaping () -> Void, settings: @escaping () -> Void, developer: (() -> Void)?,
        settle: @escaping (String) -> Void
    ) {
        (self.send, self.leave, self.settings, self.developer, self.settle) = (send, leave, settings, developer, settle)
    }
}
