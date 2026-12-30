import Seat

/// The whole screen, as the goldens hold it (`page/screen.ts` `screenOf`): the reducer's view, the
/// controls, the lens and «Лист».
public struct Screen: Equatable, Sendable, Encodable {
    public var view: PageView
    public var chrome: Chrome
    public var lens: Lens?
    public var sheet: SheetView
    /// Swift's own (CON-88): the arrivals book's page, while a visit is open.
    public var book: BookScreen?
    /// Swift's own (CON-88): the open level-up choice as its page.
    public var levelUp: LevelUpScreen?
    /// Swift's own (decision 38): the party and the coming line, while nobody asks the player.
    public var waiting: WaitingScreen?
    /// Swift's own (decision 42): a fight has opened and starts on the reader's tap.
    public var fightWaits = false
    /// Swift's own (decision 46): the rows numbered below this were told before the phone had caught up
    /// with the table, and nobody waits for them to be written out.
    public var toldBefore = 0

    /// `opening`: the table is still setting the story out where it stopped. `fightWaits`: the screen of the
    /// stop. What was under way when the fight opened is the fight's own: nobody thinks, nothing is being
    /// written, and the pill names the place, not a turn.
    public init(_ page: PageView, fightWaits: Bool = false, toldBefore: Int = 0, opening: Bool = false) {
        var view = page
        if fightWaits { (view.thinking, view.preview) = (nil, nil) }
        self.view = view
        (self.fightWaits, self.toldBefore) = (fightWaits, toldBefore)
        chrome = view.chrome()
        if fightWaits { chrome.fight = false }
        lens = view.lens()
        sheet = view.sheetView()
        book = view.bookScreen()
        levelUp = view.levelUpScreen()
        waiting = view.waitingScreen()
        waiting?.opening = opening
    }
}

/// The screen's one path (system design §4.2): every action applied in order, off the main thread.
/// Until it has applied the `seq` the table's `hello` named, it is catching up and publishes
/// nothing. A message that did not decode stops it there, `lastSeq` kept, until the app is updated.
/// A fight that opens before the reader's eyes stops it too: what follows waits for their tap (spec R2b).
public actor Feed {
    public private(set) var view = PageView()
    /// Why the screen stopped, when a known kind failed to decode.
    public private(set) var fault: String?
    /// The table's last event `seq` when the socket opened: the screen has caught up once it applied it.
    public private(set) var mark = 0
    /// The first `mark` of this run: a fight from before it is over, or well under way, and stops nothing.
    private var joined = 0
    /// How many rows the story had when the screen last caught up.
    private var toldBefore = 0
    /// The page of a story begun before is here, and its table has said nothing since: it may still be
    /// setting the game out where it stopped (nat20-table `docs/design/saves-design.md` §8).
    private var opening = false
    /// What the table sent since a fight opened, in order, until the reader goes in; nil with no fight waiting.
    private var held: [Action]?
    private let built: Built

    public init(built: Built = Built()) {
        self.built = built
    }

    /// The last event `seq` applied: a resume asks for what follows it.
    public var lastSeq: Int { view.seq }

    /// Still replaying what the table sent before this socket opened. A refused `hello` shows at once:
    /// the events it is followed by are not applied, so the mark would never be reached. So does a
    /// fight waiting for the reader.
    public var catchingUp: Bool { view.seq < mark && view.refused == nil && held == nil }

    /// Applies the actions in order, and nothing after a fault. Returns the screen once caught up, nil before.
    @discardableResult
    public func apply(_ actions: [Action]) -> Screen? {
        for action in actions where fault == nil { take(action) }
        return shown
    }

    /// The reader goes into the fight: what waited is applied. Nil when no fight waits.
    public func enterFight() -> Screen? {
        guard let waiting = held else { return nil }
        held = nil
        // A fault stops what comes after it, never what came before.
        for action in waiting { take(action) }
        return shown
    }

    /// The stage has shown the roll `id`: settled only while that roll still stands there, checked
    /// here, in order with the messages, so a newer roll is never cleared before it was shown.
    public func settle(_ id: String) -> Screen? {
        guard view.stage == id else { return nil }
        return apply([.settle])
    }

    /// A frame that did not decode: the screen stops here.
    public func stop(_ why: String) {
        fault = fault ?? why
    }

    private var shown: Screen? { catchingUp ? nil : Screen(view, fightWaits: held != nil, toldBefore: toldBefore, opening: opening) }

    private func take(_ action: Action) {
        if held != nil {
            switch action {
            case .message(.hello(let hello)) where leaves(hello): held = nil
            case .message(let message):
                held?.append(action)
                // Who came with the fight is part of the stop, not of what follows it.
                if case .event(let body) = message, view.fights.last?.start != nil { view = view.met(TableEvent(body.event)) }
                return
            case .replaced: letGo()
            // The player's own: the die on the stage was shown.
            case .answered, .settle: break
            }
        }
        if step(action) { held = [] }
    }

    /// Applies one action. True when it opened a fight the reader has not seen.
    private func step(_ action: Action) -> Bool {
        if case .message(.hello(let hello)) = action {
            mark = hello.seq ?? 0
            if leaves(hello) { (joined, toldBefore, opening) = (mark, 0, mark > 0) }
        } else if !catchingUp {
            opening = false
        }
        let (wasCatchingUp, fights) = (catchingUp, view.fights.count)
        view = view.reduce(action, built: built)
        // The die of a roll from before the mark has long been shown: the stage stays empty.
        if wasCatchingUp, !catchingUp { (view, toldBefore) = (view.settled(), view.next) }
        return view.fights.count > fights && view.seq > joined
    }

    /// A `hello` that starts the screen anew: the first, another run's, or another wire's.
    private func leaves(_ hello: Wire.HostMessage.HelloBody) -> Bool {
        view.hello?.hello.run != hello.run || hello.wire != built.wire || hello.hash != built.hash
    }

    /// Another phone took the seat: the story is told to where it went, and no fight waits here.
    private func letGo() {
        let waiting = held ?? []
        held = nil
        for action in waiting { _ = step(action) }
    }
}
