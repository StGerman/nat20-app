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

    public init(_ view: PageView) {
        self.view = view
        chrome = view.chrome()
        lens = view.lens()
        sheet = view.sheetView()
        book = view.bookScreen()
        levelUp = view.levelUpScreen()
        waiting = view.waitingScreen()
    }
}

/// The screen's one path (system design §4.2): every action applied in order, off the main thread.
/// Until it has applied the `seq` the table's `hello` named, it is catching up and publishes
/// nothing. A message that did not decode stops it there, `lastSeq` kept, until the app is updated.
public actor Feed {
    public private(set) var view = PageView()
    /// Why the screen stopped, when a known kind failed to decode.
    public private(set) var fault: String?
    /// The table's last event `seq` when the socket opened: the screen has caught up once it applied it.
    public private(set) var mark = 0
    private let built: Built

    public init(built: Built = Built()) {
        self.built = built
    }

    /// The last event `seq` applied: a resume asks for what follows it.
    public var lastSeq: Int { view.seq }

    /// Still replaying what the table sent before this socket opened. A refused `hello` shows at once:
    /// the events it is followed by are not applied, so the mark would never be reached.
    public var catchingUp: Bool { view.seq < mark && view.refused == nil }

    /// Applies the actions in order, and nothing after a fault. Returns the screen once caught up, nil before.
    @discardableResult
    public func apply(_ actions: [Action]) -> Screen? {
        for action in actions where fault == nil {
            if case .message(.hello(let hello)) = action { mark = hello.seq ?? 0 }
            let wasCatchingUp = catchingUp
            view = view.reduce(action, built: built)
            // The die of a roll from before the mark has long been shown: the stage stays empty.
            if wasCatchingUp, !catchingUp { view = view.settled() }
        }
        return catchingUp ? nil : Screen(view)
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
}
