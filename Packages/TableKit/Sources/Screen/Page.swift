import Seat

/// What the reducer holds: everything the screen draws, and the rule state behind it (nat20-table
/// `game/src/page/reduce.ts` `PageView`, ported: the goldens hold it under these names).
public struct PageView: Equatable, Sendable, Encodable {
    /// The table's `hello`; nothing is drawn before it.
    public var hello: Greeting?
    /// Why the screen will not play with this table (another wire).
    public var refused: String?
    /// The last event's number: a resume asks for what follows it.
    public var seq = 0
    public var story: [StoryLine] = []
    /// Other characters' engine lines waiting for their narration, with their rolls.
    public var held: [StoryLine] = []
    /// Every roll the seat was shown, by id.
    public var rolls: [String: RollToken] = [:]
    /// The hero's own roll on the stage, until the screen has shown it (`settle`).
    public var stage: String?
    public var ask: Asked?
    /// The ask last answered, until the table takes the answer: a `refused` reopens it.
    public var sent: Asked?
    public var dock: Dock = .waiting(on: nil)
    /// The last numbered list, while it is the human's.
    public var options: TableEvent?
    public var card: CardView?
    /// Options of the list before that the engine now lists as not open, each with why.
    public var spent: [JSONValue] = []
    public var reaction: TableEvent?
    public var question: String?
    /// Why the engine refused the last decision.
    public var refusal: String?
    public var overlay: Overlay?
    public var sheet: SheetMark?
    /// What the human's character perceives: the panel, positions, the road.
    public var situation: TableEvent?
    /// The newest panel frame, waiting for the narration of the step before it.
    public var frame: TableEvent?
    /// Everyone the character knows, the dead only as the story has told them.
    public var people: [JSONValue] = []
    public var busy: String?
    /// Swift's own (decision 38): who is thinking and whose line comes next, when the table says.
    public var thinking: Thinking?
    public var preview: String?
    public var answering = false
    public var suggest: Suggestions?
    /// The dead the story told, and the dead not yet told.
    public var told: [String] = []
    public var untold: [String] = []
    /// Each person as last seen alive.
    public var alive: [String: JSONValue] = [:]
    /// A frame with people in it was seen.
    public var sawPeople = false
    /// How many story rows there were when the panel was last refreshed.
    public var looked = 0
    /// The picture the story last opened with: the same place opens once.
    public var plate: String?
    /// The speaker of the message the last row belongs to.
    public var speaker: String?
    /// The first row since the human last answered.
    public var fresh = 0
    public var next = 0
    /// Swift's own: the party's map as last sent, and the story's lines of new ink on it (MAP-40).
    public var partyMap: PartyMap?
    public var mapNotes: [MapNote] = []
    /// Swift's own (decision 42): every fight as it opened, each after its row of the story.
    public var fights: [FightOpening] = []
    /// Swift's own (CON-156): the title of the adventure that follows this one at the same table, once this one
    /// has ended. The story then has no row that says it is over.
    public var follows: String?
    /// Swift's own (CON-88): the arrivals book while a visit is open, and the clerk's lines on it.
    public var book: BookState?
    /// Swift's own (CON-85): each creature's name and kind as the panel last listed it. The panel drops a foe who
    /// is down, and "Who's where" goes on showing the body.
    public var met: [String: Met] = [:]

    public init() {}

    /// The human's handle.
    public var me: String { hello?.hello.handle ?? "" }
    var language: String { hello?.hello.language.rawValue ?? "en" }
    /// Who rolled and what, over the engine's line. What was rolled is the engine's own English: at a Russian table
    /// the line under it says that already, in the table's words, and the English is left out.
    public func title(of roll: RollToken) -> String {
        [roll.roller, language == "en" ? roll.label : ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    /// The hero's own turn of a fight, while the table asks about it: which fight, and which round of it.
    public var heroTurn: String? {
        guard ask?.prompt == .combatTurn else { return nil }
        return "\(fights.count).\(panel?["round"]?.number ?? 0)"
    }
    /// The panel: `situation` of the situation event.
    var panel: JSONValue? { situation?.body["situation"] }

    /// How the seat names a character: the table's names, else the handle with a capital.
    func named(_ handle: String) -> String {
        hello?.hello.names?[handle] ?? (handle.prefix(1).uppercased() + handle.dropFirst())
    }
}

/// A creature as the panel last listed it.
public struct Met: Equatable, Sendable, Encodable {
    public var name: String
    public var kind: String?
}

/// The wire the app was built for: a `hello` from another is refused.
public struct Built: Equatable, Sendable {
    public var wire: Int
    public var hash: String

    public init(wire: Int = Wire.version, hash: String = Wire.hash) {
        self.wire = wire
        self.hash = hash
    }
}
