import CoreGraphics
import Foundation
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
            if page == .story { storyDot = false } else { tell(story) }
            if oldValue == .map, page != .map { (showing, mapSheet) = ([], nil) }
            guard page == .map, oldValue != .map else { return }
            // The legend is open the first time the map opens in a game, folded after (spec P3).
            legendOpen = !mapSeen
            mapSeen = true
            mapNew = false
        }
    }
    /// The place the party is at, as a model to look at.
    let model = PlaceModel()
    /// The legend at the map's foot stands open.
    public var legendOpen = false
    /// New company ink since the map was last open: a dot on Map (design §6.1).
    public var mapNew = false
    /// The pieces «Показать» fades in, and the sheet it opens on.
    public var showing: [String] = []
    public var mapSheet: String?
    private var notesSeen = 0
    /// How far the player has read, and what the rest of the screen needs of it (decision 41): the page
    /// moves under a hand many times a second, `stand` changes only when something else should.
    @ObservationIgnored var reading = Reading() {
        didSet { if reading.stand != stand { stand = reading.stand } }
    }
    private(set) var stand = Reading.Stand()
    /// What of the story is written out, and the player's speed for it (decision 46).
    private(set) var pen = Pen()
    public var speed = TextSpeed.usual
    /// Reduce Motion or VoiceOver: every row lands whole.
    @ObservationIgnored var wholeRows = false
    /// The story as last told, for the pen to go on with when a row is done.
    @ObservationIgnored private(set) var story: [StoryItem] = []
    /// The last line `stand` knows of; a newer one is not laid out yet.
    private(set) var laidOut: Int?
    /// Count the taps that ask the story for its foot, and for its next page.
    private(set) var footAsked = 0
    private(set) var turnAsked = 0
    /// The question the whole dock was opened for, by itself or by a tap: it stays open for it.
    private(set) var openedFor: String?
    /// How tall the whole dock is, and for which question.
    var whole: (question: String, height: CGFloat)?
    /// The words written and not sent.
    public var draft = Draft()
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
    var dockBottom: CGFloat = 0
    /// The line id of a new place held until the reader turns the page (decision 34).
    public var heldFrom: Int?
    /// The reader turned the last page of a game another adventure follows: its title page stands (CON-156).
    var turned = false
    /// The tap on that page was made, and the new table is on its way.
    var goingOn = false
    /// The player's own roll whose die has stopped: its line may come up (decision 55).
    private(set) var stoppedOn: String?
    /// Where the die's tile stands on the screen while it does, whose roll it is, and the taps on it.
    var tile: CGRect?
    var tileRoll: String?
    /// The row held open at the story's foot, as the page shows it now.
    var stoodRow: WaitingScreen.Row?
    var tileTaps = 0
    /// The keyboard is up: the bar of four steps aside and the dock sits on the keyboard.
    var keyboardUp = false {
        // Whoever types has read: the last line moves up with the keyboard, clear of the dock.
        didSet { if keyboardUp, !oldValue, page == .story { toFoot() } }
    }
    public var storyDot = false
    /// The map was opened once in this game (spec F3, P3): kept by the store under the run.
    public var mapSeen: Bool
    /// The ask the player last saw, kept after it closes: a refused answer reopens the same ask, which is not new.
    /// The ask «Лист» last asked a fresh sheet at, so it asks once per question.
    var sheetAsked: String?
    var seenAsk: String?
    /// What the phone vibrates for (decision 59); the app plays it.
    public private(set) var felt = Felt()
    /// What the things on the table sound with (decision 63); none in a test or a preview.
    @ObservationIgnored public var sounds: Sounds?
    @ObservationIgnored var knock = Knock()
    /// The last word the Narrator's pen was heard at, by when it began.
    @ObservationIgnored var stroked = Date.distantPast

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

    /// All that is told is read, and the story shows its foot, where the next line lands.
    func toFoot() {
        page = .story
        reading.readAll()
        footAsked += 1
    }

    /// "Read on": the next page of the story; from another page, the story where it stands.
    func readOn() {
        if page == .story { turnAsked += 1 } else { page = .story }
    }

    /// "Your turn": the dock opens over what is read.
    func open(for question: String) {
        openedFor = question
        toFoot()
    }

    func opened(for question: String?) {
        if openedFor != question { openedFor = question }
    }

    /// What the table has told by now, for the pen.
    public func hear(_ screen: Screen) { tell(StoryItem.all(screen, heldFrom: held(screen))) }

    /// The story as it is told now. The pen writes only under the player's eyes: on another page all of
    /// it lands whole, and waits there as unread text does.
    func tell(_ items: [StoryItem], at now: Date = .now) {
        story = items
        pen.take(items, at: page == .story && !wholeRows ? speed : nil, now)
    }

    /// The row being written is done.
    func turnToNext(at now: Date = .now) { tell(story, at: now) }

    /// The page stands where the next row can be read.
    func write(at now: Date = .now) { pen.begin(now) }

    /// A tap on the story: the row being written shows whole, and the next one follows.
    func hurry(at now: Date = .now) {
        guard pen.until != nil else { return }
        pen.finish(now)
        tell(story, at: now)
    }

    /// The line id the story waits at: a new place, or the player's own roll until its die has stopped.
    func held(_ screen: Screen) -> Int? {
        guard dieTurns(screen), let roll = screen.view.stage, !placeWaits(before: roll, screen) else { return heldFrom }
        let (story, at) = (screen.view.story, Self.told(roll, screen))
        // Nobody has told it yet: the next line will.
        return at < story.count ? story[at].id : screen.view.next
    }

    /// The roll whose die is on the tile, or goes there now. On the player's turn in a fight that is at once:
    /// they have just acted. Any other roll of theirs comes when all that was told before it is read.
    func thrown(_ screen: Screen) -> RollToken? {
        guard let roll = screen.view.stage, let token = screen.view.rolls[roll] else { return nil }
        if token.own || roll == tileRoll { return token }
        return placeWaits(before: roll, screen) || stand.waits || writes(screen) ? nil : token
    }

    /// The row held open for whoever comes next. The words it waited for can come while the player's die still
    /// turns and holds them back: it stays until they are shown, or the page would drop and rise again.
    func openRow(_ screen: Screen, heldFrom: Int?) -> WaitingScreen.Row? {
        if dieTurns(screen), let stoodRow { return stoodRow }
        return heldFrom == nil || heldFrom == screen.view.next ? screen.waiting?.row : nil
    }

    /// A new place that came before this roll still waits for the reader.
    private func placeWaits(before roll: String, _ screen: Screen) -> Bool {
        guard let heldFrom, let place = screen.view.story.firstIndex(where: { $0.id == heldFrom }) else { return false }
        return place < Self.told(roll, screen)
    }

    /// Where in the story this roll is told, with the place those words open; the story's end while it is not.
    private static func told(_ roll: String, _ screen: Screen) -> Int {
        let story = screen.view.story
        guard let at = story.lastIndex(where: { $0.rolls.contains(roll) }) else { return story.count }
        return at > 0 && story[at - 1].beat == .plate ? at - 1 : at
    }

    /// The player's own die is on its way: nothing in the dock speaks before it has stopped.
    func dieTurns(_ screen: Screen) -> Bool { screen.view.stage.map { $0 != stoppedOn } ?? false }

    /// "End turn" is lit now; `on` is the player's own switch.
    func endTurnLights(_ screen: Screen, on: Bool) -> Bool { on && screen.chrome.dock.nothingOffered && !dieTurns(screen) }

    /// True the first time.
    @discardableResult
    func dieStopped(on roll: String) -> Bool {
        guard stoppedOn != roll else { return false }
        stoppedOn = roll
        feel(.die)
        return true
    }

    func feel(_ what: Vibration, at now: Date = .now) { felt.feel(what, at: now) }

    /// Something told is not written out yet.
    func writes(_ screen: Screen) -> Bool { pen.writes(StoryItem.all(screen, heldFrom: held(screen))) }

    func told(upTo line: Int?) {
        if laidOut != line { laidOut = line }
    }

    /// What the table says of the words sent: refused, or asked again because they never reached it.
    public func heard(_ message: Wire.HostMessage) {
        switch message {
        case .refused: draft.comeBack()
        case .ask(let ask) where ask.id == seenAsk: draft.comeBack()
        default: break
        }
    }

    /// What the player did with the suggested moves, for the answer to a question that had them (the wire's
    /// `suggestions`); nil at any other. The clerk's rows are answers, not suggestions.
    public func met(_ screen: Screen) -> Wire.SuggestionsMet? {
        guard let ask = screen.view.ask, ask.prompt == .explore, screen.view.suggest != nil else { return nil }
        return draft.met(at: ask.id)
    }

    /// A new question is open: a dot on Story when the player is elsewhere. True when it is new.
    @discardableResult
    public func asked(_ id: String?) -> Bool {
        guard let id, id != seenAsk else { return false }
        seenAsk = id
        draft.nextQuestion()
        feel(.question)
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
    /// The player goes from a story that can't be opened any more to another one.
    public var newStory: () -> Void = {}
    /// The reader goes on to the adventure that follows at this table (CON-156).
    public var goOn: () -> Void = {}

    public init(
        send: @escaping (Wire.PlayerIntent) -> Void, leave: @escaping () -> Void, settings: @escaping () -> Void,
        settle: @escaping (String) -> Void, enterFight: @escaping () -> Void
    ) {
        (self.send, self.leave, self.settings, self.settle, self.enterFight) = (send, leave, settings, settle, enterFight)
    }
}
