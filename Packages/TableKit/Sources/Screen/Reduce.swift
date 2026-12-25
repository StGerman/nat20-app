import Seat

/// What the reducer takes: a message from the table, or one of the screen's own three actions.
public enum Action: Equatable, Sendable {
    case message(Wire.HostMessage)
    /// The human sent an answer.
    case answered
    /// The stage has shown the human's own roll.
    case settle
    /// Another phone took the seat; the words say where the game is.
    case replaced(String)

    /// The tape line as an action.
    public init(_ line: TapeLine) {
        switch line {
        case .message(let message, _): self = .message(message)
        case .answered: self = .answered
        case .settle: self = .settle
        case .replaced(let text): self = .replaced(text)
        }
    }
}

extension PageView {
    /// The screen after one action (nat20-table `page/reduce.ts`, ported rule for rule). Pure.
    public func reduce(_ action: Action, built: Built = Built()) -> PageView {
        switch action {
        case .message(let message): reduce(message, built: built)
        case .answered: answered()
        case .settle: settled()
        case .replaced(let text): replaced(text)
        }
    }

    func reduce(_ message: Wire.HostMessage, built: Built) -> PageView {
        if case .hello(let hello) = message { return greeted(hello, built: built) }
        // Nothing is drawn before an accepted `hello`.
        guard hello != nil, refused == nil else { return self }
        var page = self
        switch message {
        case .event(let body):
            guard body.seq > page.seq else { return self }
            page.seq = body.seq
            let event = TableEvent(body.event)
            return page.shown(event).landed(event)
        case .ask(let ask): return page.asked(ask.id, ask.prompt)
        case .busy(let busy):
            page.busy = busy.on
            page.thinking = Thinking(busy)
            if page.ask == nil, !page.dock.isEnded { page.dock = .waiting(on: spoken(busy.on)) }
        case .preview(let preview): page.preview = preview.text
        case .unnarrated: return page.released()
        case .answering(let answering): page.answering = answering.on
        case .suggest(let suggest): page.suggest = Suggestions(state: suggest.state, rows: suggest.rows)
        case .refused:
            // The table would not take the answer and keeps its ask open: the dock offers it again.
            guard let sent = page.sent, page.ask == nil else { return page }
            page.ask = sent
            page.sent = nil
            page.dock = page.dockFor()
        case .hello, .unknown: break
        }
        return page
    }

    private func greeted(_ hello: Wire.HostMessage.HelloBody, built: Built) -> PageView {
        if hello.wire != built.wire || hello.hash != built.hash {
            var out = PageView()
            out.refused = "wire \(hello.wire) \(hello.hash.prefix(12)), page \(built.wire) \(built.hash.prefix(12))"
            return out
        }
        // Another run starts from nothing.
        if let was = self.hello, was.hello.run != hello.run {
            var out = PageView()
            out.hello = Greeting(hello: hello)
            return out
        }
        // A new connection: what was drawn stays; what only stood at the moment goes until the table says it again.
        var page = self
        (page.busy, page.preview, page.ask, page.suggest, page.refused) = (nil, nil, nil, nil, nil)
        page.hello = Greeting(hello: hello)
        page.answering = false
        page.thinking = nil
        if !page.dock.isEnded { page.dock = .waiting(on: nil) }
        return page
    }

    private func asked(_ id: String, _ prompt: Wire.HumanPrompt) -> PageView {
        // Nothing waits for a narration while the human decides.
        var page = released()
        // A fight's options belong to the human's own turn: any other prompt means it is over.
        if page.options?.body["budget"]?.truthy == true, prompt != .combatTurn, prompt != .pick { page.options = nil }
        if !prompt.isCard { page.card = nil }
        if prompt == .book { page.book?.askedSince = true }
        page.ask = Asked(id: id, prompt: prompt)
        page.sent = nil
        page.suggest = nil
        page.dock = page.dockFor()
        return page
    }

    /// The screen has shown the roll on the stage: the token stays in the story.
    func settled() -> PageView {
        var page = self
        page.stage = nil
        return page
    }

    /// The human sent an answer: the ask is closed until the table asks again.
    func answered() -> PageView {
        guard let ask else { return self }
        var page = self
        page.ask = nil
        page.sent = ask
        if !page.dock.isEnded { page.dock = .waiting(on: spoken(page.busy)) }
        return page
    }

    /// Another window took the seat: no move is offered, and the words say where the game is.
    func replaced(_ text: String) -> PageView {
        var page = self
        (page.ask, page.sent, page.busy) = (nil, nil, text)
        page.thinking = nil
        if !page.dock.isEnded { page.dock = .waiting(on: text) }
        return page
    }

    /// The dock's form for the open ask, from its prompt and the last list.
    func dockFor() -> Dock {
        if dock.isEnded { return dock }
        guard let ask else { return .waiting(on: spoken(busy)) }
        switch ask.prompt {
        case .reaction: return .reaction(ask: ask.id, reaction: reaction)
        case .answer: return .answer(ask: ask.id, question: question)
        case .explore: return .input(ask: ask.id, options: options)
        case .book: return .book(ask: ask.id, options: options)
        case .combatTurn, .pick, .surrender, .card, .levelUp, .road: return .moves(ask: ask.id, prompt: ask.prompt, options: options)
        // A prompt this app does not know: nothing to press, the human can still type.
        case .unknown: return .input(ask: ask.id, options: nil)
        }
    }
}

/// A word the table said, as JavaScript tests it: an empty one is none.
func spoken(_ text: String?) -> String? {
    text?.isEmpty == false ? text : nil
}

extension Dock {
    var isEnded: Bool {
        if case .ended = self { return true }
        return false
    }
}
