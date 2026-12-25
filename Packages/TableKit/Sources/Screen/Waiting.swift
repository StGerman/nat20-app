import Seat

/// Who at the table is thinking now, and whose line comes next (`busy`, table CON-119).
public struct Thinking: Equatable, Sendable, Encodable {
    /// How the wire names the Narrator, here as in a `narration`.
    static let narrator = "dm"

    /// Everyone thinking: companions' handles and the Narrator's.
    public var who: [String]
    /// The one of them whose words or deed the story is waiting for.
    public var lands: String?

    /// Nil when nobody thinks, and from an older table, whose `busy` holds one line and no names.
    init?(_ busy: Wire.HostMessage.BusyBody) {
        guard let who = busy.who, !who.isEmpty else { return nil }
        (self.who, lands) = (who, busy.lands)
    }
}

/// The table while nobody asks the player (design §7.1 and §7.2, decision 38): the party for the dock's
/// row, and the story's row held open for the line that comes next.
public struct WaitingScreen: Equatable, Sendable, Encodable {
    public struct Companion: Equatable, Sendable, Encodable {
        public var handle: String
        public var name: String
        public var thinking: Bool
    }

    /// Whose line the story waits for.
    public enum Row: Hashable, Sendable, Encodable {
        case narrator
        case companion(handle: String, name: String)
    }

    /// The Narrator is thinking.
    public var narrator: Bool
    /// Every companion, always in the same order, thinking or not.
    public var companions: [Companion]
    /// Nil when everyone who thinks does so to themselves, and once the Narrator's words are coming.
    public var row: Row?
}

extension PageView {
    /// Nil when a question is open, when the game is over, and where the table sends only a line of text:
    /// an older one, or one that says another phone took the seat.
    func waitingScreen() -> WaitingScreen? {
        guard let hello, case .waiting(let line) = dock, line == nil || thinking != nil else { return nil }
        let who = Set(thinking?.who ?? [])
        // The wire gives the party no order of its own, so the handles' order keeps each face in its place.
        let companions = (hello.hello.names ?? [:]).filter { $0.key != me }.sorted { $0.key < $1.key }
            .map { WaitingScreen.Companion(handle: $0.key, name: $0.value, thinking: who.contains($0.key)) }
        return WaitingScreen(narrator: who.contains(Thinking.narrator), companions: companions, row: waitingRow())
    }

    /// The Narrator's coming words stand where the row would, so there is never one under them.
    private func waitingRow() -> WaitingScreen.Row? {
        guard let lands = thinking?.lands, spoken(preview) == nil else { return nil }
        return lands == Thinking.narrator ? .narrator : .companion(handle: lands, name: named(lands))
    }

    /// The line the story waited for has come: its row closes with it, before the table's next `busy`.
    func landed(_ event: TableEvent) -> PageView {
        guard let lands = thinking?.lands, event.body["speaker"]?.string == lands else { return self }
        var page = self
        page.thinking?.lands = nil
        return page
    }
}
