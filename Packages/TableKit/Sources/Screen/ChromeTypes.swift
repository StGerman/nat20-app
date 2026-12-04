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

        private enum CodingKeys: String, CodingKey {
            case number = "n"
            case id, label, cost, summary, side
        }
    }

    public struct Pill: Equatable, Sendable, Encodable {
        public var text: String
        public var mine: Bool
    }

    public struct Me: Equatable, Sendable, Encodable {
        public var name: String
        public var initial: String
        public var hp: Double
        public var hpMax: Double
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
    public var me: Me?
    public var dock: DockChrome
    public var tabs: Tabs
    public var stage: Bool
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
            public var answers: [Answer]?
        }

        public struct Answer: Equatable, Sendable, Encodable {
            public var number: Int
            public var label: String

            private enum CodingKeys: String, CodingKey {
                case number = "n"
                case label
            }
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
    }

    public struct Card: Equatable, Sendable, Encodable {
        public struct Choice: Equatable, Sendable, Encodable {
            public var id: String
            public var text: String
            public var number: Int?
            public var votes: [Vote]

            private enum CodingKeys: String, CodingKey {
                case number = "n"
                case id, text, votes
            }
        }

        public struct Vote: Equatable, Sendable, Encodable {
            public var who: String
            public var name: String
            public var initial: String
            public var mine: Bool
        }

        public var asked: Bool
        public var decided: String?
        public var choices: [Choice]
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
}
