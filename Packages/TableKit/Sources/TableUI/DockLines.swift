import ArtCache
import Screen
import Seat
import SwiftUI

/// The moves of the whole dock, top to bottom: the table's line on a refused move, the card or the
/// question, then each move a whole line (a fight's moves as tiles, with "End turn" under them), and
/// "What else" last and quieter when the table has more than the lines show.
struct DockLines: View {
    let screen: Screen
    let lines: DockParts.Lines
    @Bindable var state: TableViewState
    let words: TableWords
    let art: ArtCache?
    let actions: TableActions

    @Environment(\.lightsEndTurn) private var lights

    private var dock: DockChrome { screen.chrome.dock }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let refusal = dock.refusal { Text(refusal).font(.footnote).foregroundStyle(Theme.ink2) }
            // A fight turn lists no closed move: they wait in "What else" with their reasons (decision 32).
            if lines != .fight { ForEach(dock.spent, id: \.self) { Text($0).font(.footnote).foregroundStyle(Theme.ink2) } }
            if let text = screen.view.card?.card["text"]?.string { Text(text).font(Typeface.narration) }
            if isPick {
                // A pick (whom to strike, where to go) can be left without choosing.
                PickHead(back: dock.sheet?.pickBack ?? words.back, title: dock.sheet?.lead) { actions.send(.back) }
            } else if let lead = dock.sheet?.lead ?? dock.sheet?.question {
                Text(lead).font(Typeface.narration).foregroundStyle(Theme.ink)
            }
            if let search = dock.search { SearchRow(text: search.line) { actions.send(.text(.init(text: search.says))) } }
            if lineCount > 6 {
                // A long pick scrolls within the dock rather than run off the screen.
                ScrollView { VStack(alignment: .leading, spacing: 6) { moves } }.frame(height: 340)
            } else {
                moves
            }
            if let note = dock.sheet?.pickNote {
                Text(note).font(.footnote).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("dock.pickNote")
            }
        }
    }

    private var lineCount: Int {
        lines == .pick ? (dock.sheet?.groups.flatMap(\.moves).count ?? 0) : dock.chips.count
    }

    private var isPick: Bool { screen.view.ask?.prompt == .pick }

    @ViewBuilder private var moves: some View {
        switch lines {
        case .none: EmptyView()
        case .reaction: if let reaction = dock.sheet?.reaction { reactionLines(reaction) }
        case .card: if let card = dock.card { cardLines(card) }
        case .pick: pickLines
        case .fight: tiles
        case .moves:
            ForEach(dock.chips, id: \.number) { move in
                MoveLine(text: move.label, style: .plain) { actions.send(.option(.init(number: move.number))) }
            }
        case .suggested(let rows): SuggestedLines(rows: rows) { state.draft.take($0, line: $1) }.transition(.closing)
        case .elsewhere: EmptyView()
        }
        // One view whatever stands over it, so that it stays when the rows close.
        if hasWhatElse, let more = dock.more { MoveLine(text: more, style: .quiet) { state.overlay = .moves } }
    }

    private var hasWhatElse: Bool {
        switch lines {
        case .moves, .suggested, .elsewhere: true
        case .none, .reaction, .card, .pick, .fight: false
        }
    }

    @ViewBuilder private func cardLines(_ card: DockChrome.Card) -> some View {
        ForEach(card.choices, id: \.id) { choice in
            MoveLine(text: choice.text, votes: choice.votes, style: choice.id == card.decided ? .accent : .plain) {
                choice.number.map { actions.send(.option(.init(number: $0))) }
            }
            .disabled(choice.number == nil || !card.asked || !dock.open)
        }
        if let own = card.own { Text(own).font(.footnote).foregroundStyle(Theme.ink2) }
        // The line that fell once the card was decided (the table's words).
        if let fell = card.fell { Text(fell).font(Typeface.narration).foregroundStyle(Theme.ink) }
    }

    private var pickLines: some View {
        ForEach(dock.sheet?.groups.flatMap(\.moves) ?? [], id: \.number) { move in
            if let going = move.going {
                GoLine(move: move, going: going, art: art) { actions.send(.option(.init(number: move.number))) }
            } else {
                MoveLine(text: move.label, side: move.side, style: .plain) { actions.send(.option(.init(number: move.number))) }
            }
        }
    }

    /// A reaction on offer is filled with the accent, and "no" is the quiet line; several on offer are
    /// ordinary numbered lines (Stas, 2026-12-04).
    @ViewBuilder private func reactionLines(_ reaction: DockChrome.Sheet.Reaction) -> some View {
        if let answers = reaction.answers {
            ForEach(answers, id: \.number) { answer in
                MoveLine(text: answer.label, style: .plain) { actions.send(.option(.init(number: answer.number))) }
            }
        } else {
            MoveLine(text: [reaction.yes, reaction.what].compactMap(\.self).joined(separator: ": "), style: .accent) {
                actions.send(.reaction(.init(take: true)))
            }
        }
        MoveLine(text: reaction.no, style: .quiet) { actions.send(.reaction(.init(take: false))) }
    }

    /// A fight turn: each move a line with its mark, cost and target; "What else" and "End turn" as two
    /// quiet halves under them (design §7.1, variant F).
    private var tiles: some View {
        VStack(spacing: 6) {
            // The turn's main move is made: one told line, no list (decision 32).
            if dock.mainMade {
                Text(dock.saysMore(lights) ? words.mainMade : words.mainMadeAlone)
                    .font(.subheadline).foregroundStyle(Theme.ink2).frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("dock.mainMade")
            }
            ForEach(dock.fightLines ?? dock.chips, id: \.number) { move in
                FightLine(move: move, band: band(move), art: art) { actions.send(.option(.init(number: move.number))) }
            }
            FightHalves(
                more: dock.more, endTurn: dock.endTurn, lit: state.endTurnLights(screen, on: lights),
                openMore: { state.overlay = .moves },
                end: { actions.send(.option(.init(number: $0))) })
        }
    }
}

extension DockChrome {
    /// The turn's main move is made and the dock has no line to offer, neither a strike nor a healing: "End
    /// turn" lights up (decision 57). What stands in "What else" does not count.
    var nothingOffered: Bool { mainMade && (fightLines ?? chips).isEmpty }

    /// "You still have time for something small." Beside a lit "End turn" it would be a second answer, so there
    /// it stands only over a line the dock offers.
    func saysMore(_ lights: Bool) -> Bool { bonusLeft && !(lights && nothingOffered) }
}

extension DockLines {
    /// How the one a healing line is for stands, in harm, and a struck foe who lies there: the table's band word for bloodied, and
    /// "unconscious" for down (the band's «вне боя» read as "only out of a fight").
    func band(_ move: Chrome.Move) -> String? {
        switch move.healthBand {
        case "bloodied": Words(screen.chrome.language).text("ui.panel.health.bloodied")
        case "down": words.unconscious
        default: nil
        }
    }
}

/// One move, a whole sentence on a line 44 high.
struct MoveLine: View {
    enum Style { case plain, accent, quiet }

    let text: String
    var side: String?
    /// What the move does, under its name.
    var under: String?
    var votes: [DockChrome.Card.Vote] = []
    let style: Style
    /// A line of the dock shrinks under a finger, a row of a sheet's list only darkens.
    var shrinks = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(text).font(.body.weight(style == .quiet ? .regular : .semibold))
                    if let under { Text(under).font(.footnote).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                if let side { Text(side).font(.footnote).foregroundStyle(Theme.ink2) }
                ForEach(votes, id: \.who) { vote in
                    Text(vote.initial).font(.caption2.weight(.bold)).frame(width: 24, height: 24).background(Theme.fill2, in: Circle())
                        .overlay(Circle().strokeBorder(vote.mine ? Theme.accent : .clear, lineWidth: 2))
                        .accessibilityLabel(vote.name)
                }
            }
            .foregroundStyle(style == .accent ? Theme.onAccent : style == .quiet ? Theme.ink2 : Theme.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, under == nil ? 0 : 10)
            .frame(minHeight: 44)
            .background(background, in: RoundedRectangle(cornerRadius: 18))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(in: RoundedRectangle(cornerRadius: 18), on: style == .plain ? .fill : .other, shrinks: shrinks))
    }

    private var background: Color {
        switch style {
        case .plain: Theme.fill
        case .accent: Theme.accent
        case .quiet: .clear
        }
    }
}
