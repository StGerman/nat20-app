import Screen
import Seat

/// What stands under the health line in the dock (design §7.1): one thing at a time, never over text the
/// player has not read (decision 41), and never before it is written out (decision 46).
enum DockFace: Equatable {
    case readOn, turnPage, intoFight, leave
    /// The story can't be opened any more: the way to another one.
    case newStory
    /// The question whole, for the question it is open for.
    case whole(String)
    /// The question is there, and its moves would cover something unread: a tap opens them.
    case yourTurn(String)
    /// The question has just come, and what it would cover is not measured yet.
    case measuring(String)
    /// A card the player has answered would cover something unread: one line of it, and a tap opens it.
    case card(String)
    case waiting(WaitingScreen)
    case folded

    /// The question or the card whose whole dock must be measured before it may open.
    var asked: String? {
        switch self {
        case .yourTurn(let question), .measuring(let question), .card(let question): question
        default: nil
        }
    }
}

extension TableViewState {
    func face(_ screen: Screen) -> DockFace {
        let dock = screen.chrome.dock
        let held = heldFrom != nil || screen.fightWaits
        // A card stays whole after the vote too, read-only, so the others' votes and the decision show.
        let asks = (dock.open || dock.card != nil) && page == .story && !held
        let question = Self.question(screen)
        if asks, openedFor == question, dock.open || !stand.waits { return .whole(question) }
        if stand.waits { return .readOn }
        // Whatever comes next, it comes after the last word (decision 46).
        if writes(screen), let party = screen.waiting ?? screen.view.party() { return .waiting(party) }
        // The last page of a game that goes on as another turns on every page, as a held place's does (CON-156).
        if heldFrom != nil || screen.view.follows != nil { return .turnPage }
        if screen.fightWaits { return .intoFight }
        if dock.form == "ended", page == .story { return screen.view.dock.left == .lost ? .newStory : .leave }
        if asks {
            switch cover(question, screen) {
            case .nothing: return .whole(question)
            case .unknown: return dock.open ? .measuring(question) : .whole(question)
            case .unread: return dock.open ? .yourTurn(question) : .card(question)
            }
        }
        if let waiting = screen.waiting { return .waiting(waiting) }
        return .folded
    }

    /// One question of one moment: after the player's answer the same question, asked again, is another.
    private static func question(_ screen: Screen) -> String {
        "\(screen.chrome.dock.open ? screen.view.ask?.id ?? "" : "card") \(screen.view.fresh)"
    }

    /// What the whole dock would cover.
    private enum Cover {
        case nothing, unread, unknown
    }

    private func cover(_ question: String, _ screen: Screen) -> Cover {
        guard let whole, whole.question == question else { return .unknown }
        // The page keeps 8 clear of either bar, and the story ends 16 under its last row: with less room
        // than that the page would stop at the first unread row, and the dock fold for it again.
        guard let unread = stand.unread, unread <= dockBottom - whole.height - topBarBottom - 32 else { return .unread }
        return laidOut == screen.view.story.last?.id ? .nothing : .unknown
    }
}

extension DockChrome.Card {
    /// The card in one line: what the table decided, or else what the player said to it.
    var line: String? {
        let choice = choices.first { $0.id == decided } ?? choices.first { $0.votes.contains(where: \.mine) }
        return choice?.text ?? own
    }
}
