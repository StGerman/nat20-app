import CoreGraphics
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
        /// Every roll of a told line (decision 35).
        case rolls([String])
        case moves
        case person(String)

        public var id: String {
            switch self {
            case .hero: "hero"
            case .rolls(let ids): "rolls \(ids.joined(separator: ","))"
            case .moves: "moves"
            case .person(let id): "person \(id)"
            }
        }
    }

    public var page: Page = .story {
        didSet {
            if page == .story { storyDot = false }
            // People takes the story's place on the screen, so the story comes back opened at its foot.
            if page == .people { atFoot = true }
            if oldValue == .map, page != .map { (showing, mapSheet) = ([], nil) }
            guard page == .map, oldValue != .map else { return }
            // The legend is open the first time the map opens in a game, folded after (spec P3).
            legendOpen = !mapSeen
            mapSeen = true
            mapNew = false
        }
    }
    /// The legend at the map's foot stands open.
    public var legendOpen = false
    /// New company ink since the map was last open: a dot on Map (design §6.1).
    public var mapNew = false
    /// The pieces «Показать» fades in, and the sheet it opens on.
    public var showing: [String] = []
    public var mapSheet: String?
    private var notesSeen = 0
    /// The story stands at its foot, where the next line lands; false once the player scrolls back.
    var atFoot = true
    /// Counts the taps that ask the story back to its foot.
    private(set) var footAsked = 0
    public var typed = ""
    public var overlay: Overlay?
    /// A question opened while the player was on another page (spec F3).
    /// A new place holding the page before its scene shows (scene opening J), and the last opener seen.
    public var opening: Opening?
    var openerSeen: Int?
    /// The opening running now; a newer place cancels it.
    var turning: Task<Void, Never>?
    /// Where the bars stand over the pages, in the window: the story keeps their room as its margins.
    var topBarBottom: CGFloat = 0
    var dockTop: CGFloat = 0
    /// The line id of a new place held until the reader turns the page (decision 34).
    public var heldFrom: Int?
    /// The keyboard is up: the bar of four steps aside and the dock sits on the keyboard.
    var keyboardUp = false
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

    /// The story's lines of new ink: a new one dots Map while the player is elsewhere.
    func noted(_ count: Int) {
        // A rebuilt screen (another run) starts its count again.
        if count < notesSeen { (notesSeen, showing, mapSheet) = (count, [], nil) }
        guard count > notesSeen else { return }
        notesSeen = count
        if page != .map { mapNew = true }
    }

    /// «Показать»: the map opens at the note, its new pieces fading in.
    func show(_ fresh: [String], on sheet: String?) {
        showing = fresh
        mapSheet = sheet
        page = .map
    }

    /// The dock's words name a wait the player can't see: a tap on them shows it.
    func toFoot() {
        page = .story
        atFoot = true
        footAsked += 1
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
    public var send: (Wire.PlayerIntent) -> Void
    public var leave: () -> Void
    public var settings: () -> Void
    /// The stage has shown the player's own roll, by its id.
    public var settle: (String) -> Void
    /// The player goes into the fight that waits for them (decision 42).
    public var enterFight: () -> Void

    public init(
        send: @escaping (Wire.PlayerIntent) -> Void, leave: @escaping () -> Void, settings: @escaping () -> Void,
        settle: @escaping (String) -> Void, enterFight: @escaping () -> Void
    ) {
        (self.send, self.leave, self.settings, self.settle, self.enterFight) = (send, leave, settings, settle, enterFight)
    }
}
