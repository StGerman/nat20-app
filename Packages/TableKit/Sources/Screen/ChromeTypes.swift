import Seat

/// What the controls show (`page/chrome.ts` `Chrome`): the title, the dock and its sheet, as values.
public struct Chrome: Equatable, Sendable, Encodable {
    /// One numbered move, as a chip or as a row of the sheet.
    public struct Move: Equatable, Sendable, Encodable {
        public var number: Int
        public var id: String
        public var label: String
        /// A chip's second line: what it costs.
        public var cost: String?
        public var summary: String?
        /// A row's right side: what is left of a limited use, or its cost out of a fight.
        public var side: String?
        /// Swift's own: the handle of the move's one target, when the table names it, for its face.
        public var targetHandle: String?
        /// Swift's own (table #613): the move's own name and its target's, apart from the label.
        public var moveName: String?
        public var targetName: String?
        // Swift's own: the target stands in reach, so no walk is needed (absent: no target).
        // swiftlint:disable:next discouraged_optional_boolean - absent when the move has no target
        public var targetInReach: Bool?
        /// Swift's own: the move's kind (`about.id`), for its mark, and whether it opens a pick of targets.
        public var moveKind: String?
        public var opensPick = false
        /// Swift's own (decision 33): what is left of a limited move, "2 left", shown in place of its cost.
        public var usesLeft: String?
        /// Swift's own: how the one a healing line is for stands ("bloodied" or "down"), and "down" on a strike at a fallen foe.
        public var healthBand: String?
        /// Swift's own: the table marks the move as healing (`about.heals`), for its mark.
        public var moveHeals = false
        /// Swift's own (decision 37): on a line of the "Go" pick, what the walk is for and how it gets there.
        public var going: Going?

        private enum CodingKeys: String, CodingKey {
            case number = "n"
            case id, label, cost, summary, side, targetHandle, moveName, targetName, targetInReach, moveKind, opensPick, usesLeft,
                healthBand, moveHeals, going
        }
    }

    /// A line of the "Go" pick (table CON-111, design §7.1): a purpose on its first step, a place on its second.
    public struct Going: Equatable, Sendable, Encodable {
        /// Someone the line leads to, for their face.
        public struct Face: Equatable, Sendable, Encodable {
            public var handle: String
            public var name: String
        }

        /// The table's purpose ("foe", "friend", "thing", "spot", "step_back", "way_out"), for the mark.
        public var purpose: String
        /// The line under the name: what the purpose is good for, or where the creature stands.
        public var under: String?
        /// "on_foot", "running" or "part_way"; absent on a purpose that opens its places.
        public var reach: String?
        /// The reach in the table's words, with what it costs.
        public var reachLine: String?
        /// On a purpose that opens a pick, whom its lines lead to.
        public var faces: [Face] = []
    }

    public struct Pill: Equatable, Sendable, Encodable {
        public var text: String
        public var mine: Bool
    }

    public struct Hero: Equatable, Sendable, Encodable {
        public var name: String
        public var initial: String
        public var hp: Double
        public var hpMax: Double
        /// At half of the Hit Points or fewer, where the table says "bloodied" (decision 40).
        public var low: Bool
        public var health: String
        public var hpText: String
    }

    public struct Tabs: Equatable, Sendable, Encodable {
        public var story: String
        public var `where`: String
        public var sheet: String
        public var people: String
        public var canWhere: Bool
    }

    public var seq: Int
    public var language: String
    public var title: String
    public var `where`: String?
    public var pill: Pill?
    public var me: Hero?
    public var dock: DockChrome
    public var tabs: Tabs
    public var stage: Bool
    // swiftlint:disable:next discouraged_optional_boolean - the page's `fight?: boolean`: unknown, no and yes are three screens
    public var fight: Bool?
    public var place: JSONValue?
    public var sheetStale: Bool
}

/// The dock's controls.
public struct DockChrome: Equatable, Sendable, Encodable {
    public struct Sheet: Equatable, Sendable, Encodable {
        public struct Reaction: Equatable, Sendable, Encodable {
            public var yes: String
            public var no: String
            public var what: String?
            public var answers: [DockChrome.Answer]?
        }

        public struct Group: Equatable, Sendable, Encodable {
            public var title: String?
            public var moves: [Chrome.Move]
        }

        public struct Closed: Equatable, Sendable, Encodable {
            public var title: String
            public var rows: [Row]
        }

        public struct Row: Equatable, Sendable, Encodable {
            public var name: String
            public var message: String
        }

        /// It is the ask itself and stands open.
        public var forced: Bool
        public var lead: String?
        public var question: String?
        public var reaction: Reaction?
        public var groups: [Group] = []
        public var closed: Closed?
        /// Swift's own (table CON-111): the step a pick's back button returns to, and the quiet line under its list.
        public var pickBack: String?
        public var pickNote: String?
    }

    /// One of a reaction's answers, by its number.
    public struct Answer: Equatable, Sendable, Encodable {
        public var number: Int
        public var label: String

        private enum CodingKeys: String, CodingKey {
            case number = "n"
            case label
        }
    }

    /// One of a card's choices and the votes on it.
    public struct CardChoice: Equatable, Sendable, Encodable {
        public var id: String
        public var text: String
        public var number: Int?
        public var votes: [Card.Vote]

        private enum CodingKeys: String, CodingKey {
            case number = "n"
            case id, text, votes
        }
    }

    public struct Card: Equatable, Sendable, Encodable {
        public struct Vote: Equatable, Sendable, Encodable {
            public var who: String
            public var name: String
            public var initial: String
            public var mine: Bool
        }

        public var asked: Bool
        public var decided: String?
        public var choices: [DockChrome.CardChoice]
        public var own: String?
        public var fell: String?
    }

    public struct Budget: Equatable, Sendable, Encodable {
        public var label: String
        public var spent: Bool
        public var value: Double?
    }

    public var form: String
    public var ask: String?
    public var placeholder: String
    /// An ask is open: what is typed can be sent.
    public var open: Bool
    public var refusal: String?
    public var spent: [String]
    public var chips: [Chrome.Move]
    public var endTurn: Chrome.Move?
    public var more: String?
    public var sheet: Sheet?
    public var card: Card?
    public var budget: [Budget]?
    /// Swift's own (design §7.1, decisions 32 and 33): a fight turn's lines, each with its reason; the
    /// turn's main move is made; a Bonus Action is still there.
    public var fightLines: [Chrome.Move]?
    public var mainMade = false
    public var bonusLeft = false
    /// Swift's own (CON-59): «Обыскать павших» after a fight.
    public var search: SearchLine?
}
