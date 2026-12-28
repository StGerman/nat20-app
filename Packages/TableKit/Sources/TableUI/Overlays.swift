import ArtCache
import Screen
import SwiftUI

/// What opens over the table: «Лист», a roll's fine print, or every move the table offers.
struct OverlaySheet: View {
    let overlay: TableViewState.Overlay
    let screen: Screen
    let words: TableWords
    let art: ArtCache?
    let choose: (Int) -> Void
    /// Sends the hero's own words: a thing's button on «Лист».
    let say: (String) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                switch overlay {
                case .hero:
                    HeroSheet(
                        sheet: screen.sheet, later: Words(screen.chrome.language).text("ui.page.sheetLater"),
                        words: BagWords(screen.chrome.language), art: art, say: say)
                case .rolls(let ids): ForEach(ids, id: \.self) { roll($0) }
                case .moves: moves
                case .person(let id):
                    if let person = screen.view.people.map(Person.init).first(where: { $0.id == id }) {
                        PersonCard(person: person, words: words, art: art)
                    } else {
                        // Gone from the list while the card was open: it says so rather than stand empty.
                        Text(words.states["elsewhere"] ?? "").font(.subheadline).foregroundStyle(Theme.ink2)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.ground)
        // «Лист» stands whole, as the canvas draws it: at half height an opened thing's buttons fall below the fold.
        .presentationDetents(overlay == .hero ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("overlay.\(overlay.id)")
    }

    /// "Roll no. 11", what was rolled and by whom, in the engine's fine print.
    @ViewBuilder private func roll(_ id: String) -> some View {
        Text(words.roll(id)).font(Typeface.place)
        if let token = screen.view.rolls[id] {
            Text([token.roller, token.label].filter { !$0.isEmpty }.joined(separator: " · ")).font(.headline)
            Text(token.text).font(Typeface.finePrint).foregroundStyle(Theme.ink2)
        }
    }

    /// Every move by what it costs, and those not open now with why.
    @ViewBuilder private var moves: some View {
        let sheet = screen.chrome.dock.sheet
        ForEach(Array((sheet?.groups ?? []).enumerated()), id: \.offset) { _, group in
            if let title = group.title { Text(title.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(Theme.ink3) }
            ForEach(group.moves, id: \.number) { move in
                MoveLine(text: move.label, side: move.side, under: group.told(move), style: .plain, shrinks: false) { choose(move.number) }
            }
        }
        if let closed = sheet?.closed {
            Text(closed.title.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(Theme.ink3)
            ForEach(closed.rows, id: \.name) { row in
                Text("\(row.name): \(row.message)").font(.footnote).foregroundStyle(Theme.ink2)
            }
        }
    }
}

/// «Лист» as grouped rows: the stats as tiles, the bag under them, the rest as a label over its parts.
struct HeroSheet: View {
    let sheet: SheetView
    let later: String
    let words: BagWords
    let art: ArtCache?
    let say: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if let title = sheet.title { Text(title).font(Typeface.place) }
            Spacer(minLength: 0)
            Button {
                dismiss()
            } label: {
                Text(words.done).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(minHeight: 36)
                    .background(Theme.fill, in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle(in: Capsule(), inset: EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0)))
            .accessibilityIdentifier("sheet.done")
        }
        if let sub = sheet.sub { Text(sub).font(.subheadline).foregroundStyle(Theme.ink2) }
        if sheet.later { Text(later).font(.footnote).foregroundStyle(Theme.ink2) }
        rows(sheet.stats)
        if let bag = sheet.bag { BagRows(bag: bag, words: words, art: art, say: say) }
        if let powers = sheet.powers { PowerRows(powers: powers, words: words) }
        rows(sheet.rest)
    }

    private func rows(_ rows: [SheetView.Row]) -> some View {
        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
            switch row {
            case .tiles(let tiles):
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                    ForEach(tiles, id: \.label) { tile in
                        VStack(spacing: 2) {
                            Text(tile.label).font(.caption2.weight(.semibold)).foregroundStyle(Theme.ink3)
                            Text(tile.value).font(.headline)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 8).background(Theme.fill, in: RoundedRectangle(cornerRadius: 14))
                    }
                }
            case .parts(let label, let parts):
                VStack(alignment: .leading, spacing: 2) {
                    if let label { Text(label.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(Theme.ink3) }
                    ForEach(parts, id: \.self) { Text($0).font(.callout) }
                }
            }
        }
    }
}

/// The die on the stage for the player's own roll, once per roll id, with the engine's number; then
/// the token stays in the story (`settle`). It is the engine's number and never one of the app's own.
struct Stage: View {
    let screen: Screen
    let settle: (String) -> Void

    var body: some View {
        if let id = screen.view.stage, let token = screen.view.rolls[id] {
            Text(face(token))
                .font(Typeface.literata(56, relativeTo: .largeTitle).weight(.semibold))
                .minimumScaleFactor(0.4)
                .lineLimit(1)
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 16)
                .frame(minWidth: 120, maxWidth: 260, minHeight: 120, maxHeight: 120)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26))
                .accessibilityIdentifier("stage")
                .task(id: id) {
                    // Cancelled (another roll took the stage, or the view went): this roll does not settle.
                    do { try await Task.sleep(for: .seconds(1.4)) } catch { return }
                    settle(id)
                }
        }
    }

    /// Every face the engine rolled, in its order (advantage and disadvantage roll two).
    private func face(_ token: RollToken) -> String {
        let faces = token.d20.isEmpty ? [token.total] : token.d20
        return faces.map { $0 == $0.rounded() ? String(Int($0)) : String($0) }.joined(separator: " · ")
    }
}
