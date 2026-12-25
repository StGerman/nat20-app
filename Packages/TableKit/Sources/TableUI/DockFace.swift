import Screen

/// What stands under the health line in the dock (design §7.1): one thing at a time, and never over
/// text the player has not read (decision 41).
enum DockFace: Equatable {
    case readOn, turnPage, intoFight, leave
    /// The question whole, for the question it is open for.
    case whole(String)
    /// The question is there, and its moves would cover something unread: a tap opens them.
    case yourTurn(String)
    /// The question has just come, and what it would cover is not measured yet.
    case measuring(String)
    case waiting(WaitingScreen)
    case folded

    /// The question whose dock must be measured before it may open.
    var asked: String? {
        switch self {
        case .yourTurn(let question), .measuring(let question): question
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
        if asks, dock.open, openedFor == question { return .whole(question) }
        if stand.waits { return .readOn }
        if heldFrom != nil { return .turnPage }
        if screen.fightWaits { return .intoFight }
        if dock.form == "ended", page == .story { return .leave }
        if asks {
            switch cover(question, screen) {
            case .nothing: return .whole(question)
            case .unknown: return dock.open ? .measuring(question) : .whole(question)
            case .unread: if dock.open { return .yourTurn(question) }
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
        guard let whole, whole.question == question, laidOut == screen.view.story.last?.id else { return .unknown }
        guard let unread = stand.unread else { return .unread }
        return unread <= dockBottom - whole.height - topBarBottom - 16 ? .nothing : .unread
    }
}
