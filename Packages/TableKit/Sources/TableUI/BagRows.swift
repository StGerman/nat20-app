import ArtCache
import Screen
import SwiftUI

/// The bag on «Лист» (docs/inventory-design.md §4.3, the canvas page Carry): «При тебе», «В мешке» and
/// «Кошелёк» under the health; each thing a row that opens in place to its lines and its buttons.
struct BagRows: View {
    let bag: BagView
    let words: BagWords
    let art: ArtCache?
    /// Sends the hero's own words to the table.
    let say: (String) -> Void
    @State private var giving: BagView.Thing?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            group(words.onYou, bag.onYou)
            group(words.inPack, bag.inPack)
            if let purse = bag.purse {
                VStack(alignment: .leading, spacing: 4) {
                    SheetHeading(text: words.purse)
                    Text(purse).font(.callout)
                }
            }
        }
        .sheet(item: $giving) { thing in
            GivePanel(thing: thing, friends: bag.friends, words: words, art: art) { line in
                giving = nil
                if let line { say(line) }
            }
        }
    }

    /// A group with nothing in it is left out.
    @ViewBuilder private func group(_ title: String, _ things: [BagView.Thing]) -> some View {
        if !things.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                SheetHeading(text: title)
                ForEach(things, id: \.key) { thing in
                    row(thing)
                    Rectangle().fill(Theme.rule).frame(height: 1)
                }
            }
        }
    }

    private func row(_ thing: BagView.Thing) -> some View {
        OpeningRow(name: thing.name, side: thing.worn, sideColor: Theme.harm, words: words, identifier: "bag.thing") { details(thing) }
    }

    private func details(_ thing: BagView.Thing) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(thing.lines, id: \.self) { OpenedLine(text: $0) }
            if !thing.moves.isEmpty || canGive(thing) {
                // The buttons wrap: «Свыкнуться на привале» does not share a narrow line.
                FlowLayout(spacing: 8, rowSpacing: 8) {
                    ForEach(thing.moves, id: \.line) { move in
                        BagButton(text: move.line, leads: move == thing.moves.first) { say(move.says) }
                    }
                    if canGive(thing) {
                        BagButton(text: words.give, leads: thing.moves.isEmpty) { giving = thing }
                            .accessibilityIdentifier("bag.give")
                    }
                }
                // Between questions the buttons stand but wait, as the dock's field does.
                .disabled(!bag.open)
                .opacity(bag.open ? 1 : 0.4)
            }
        }
    }

    private func canGive(_ thing: BagView.Thing) -> Bool { thing.give != nil && !bag.friends.isEmpty }
}

extension BagView.Thing: Identifiable {
    public var id: String { key }
}

/// A thing's button: the first in the accent's tint, the others quiet (canvas Carry).
private struct BagButton: View {
    let text: String
    let leads: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(leads ? Theme.accent : Theme.ink)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .frame(minHeight: 44)
                .background(leads ? Theme.accent.opacity(0.12) : Theme.fill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(in: Capsule(), on: leads ? .other : .fill))
    }
}

/// «Кому отдать?» (docs/inventory-design.md §4.3): the party here with their faces and how they stand,
/// and a way out. A pick closes the panel with the hero's words, the way out with none.
struct GivePanel: View {
    let thing: BagView.Thing
    let friends: [BagView.Friend]
    let words: BagWords
    let art: ArtCache?
    let done: (String?) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(words.giveWhom).font(Typeface.place).accessibilityAddTraits(.isHeader)
                Text(thing.name).font(.subheadline).foregroundStyle(Theme.ink2)
                ForEach(friends, id: \.handle) { friend in
                    Button {
                        done(thing.handed(to: friend))
                    } label: {
                        HStack(spacing: 12) {
                            Portrait(handle: friend.handle, name: friend.name, size: 40, art: art).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(friend.name).font(.callout.weight(.semibold))
                                Text(friend.health).font(.footnote).foregroundStyle(friend.hurt ? Theme.harm : Theme.ink2)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressRow)
                    .accessibilityIdentifier("give.\(friend.handle)")
                    Rectangle().fill(Theme.rule).frame(height: 1)
                }
                Button {
                    done(nil)
                } label: {
                    Text(words.keep).font(.callout.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.fill, in: Capsule())
                }
                .buttonStyle(PressStyle(in: Capsule()))
                .padding(.top, 8)
            }
            .padding(24)
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.ground)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// «Обыскать павших» at the top of the dock after a fight (docs/inventory-design.md §4.2), one line for
/// all the fallen.
struct SearchRow: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Mark.search.image.resizable().frame(width: 16, height: 16)
                    .frame(width: 30, height: 30).background(Theme.fill2, in: Circle())
                Text(text).font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 10)
            .frame(minHeight: 48)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(in: RoundedRectangle(cornerRadius: 16)))
        .accessibilityIdentifier("dock.search")
    }
}

/// «В мешке новое: палка» under the Narrator's line: a tap opens «Лист» on the bag.
struct FoundLine: View {
    let text: String
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Mark.backpack.image.resizable().frame(width: 15, height: 15)
                Text(text).font(.subheadline).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Theme.ink2)
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressRow)
        .accessibilityIdentifier("story.found")
    }
}

/// The bag's own frame words, which the table does not send; each thing's lines and buttons are the table's.
struct BagWords: Sendable {
    let onYou: String
    let inPack: String
    let purse: String
    let give: String
    let giveWhom: String
    let keep: String
    /// Closes «Лист».
    let done: String
    /// What VoiceOver says of a row.
    let opened: String
    let closed: String
    /// What heads the spells and the features (`PowerRows`), as the table's own sheet text has them.
    let cantrips: String
    let spells: String
    let features: String

    init(_ language: String) {
        let words =
            language == "ru"
            ? [
                "При тебе", "В мешке", "Кошелёк", "Дать…", "Кому отдать?", "Не отдавать", "Готово", "раскрыто", "свёрнуто",
                "Простые заклинания",
                "Заклинания", "Умения",
            ]
            : [
                "On you", "In your pack", "Purse", "Give…", "Give it to whom?", "Keep it", "Done", "open", "closed", "Cantrips", "Spells",
                "Features",
            ]
        (onYou, inPack, purse, give) = (words[0], words[1], words[2], words[3])
        (giveWhom, keep, done) = (words[4], words[5], words[6])
        (opened, closed) = (words[7], words[8])
        (cantrips, spells, features) = (words[9], words[10], words[11])
    }
}
