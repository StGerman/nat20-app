import Screen
import SwiftUI

/// The hero's spells and features on «Лист» (table CHR-33), under the bag and in its way: each a row that
/// opens in place to what it does.
struct PowerRows: View {
    let powers: PowersView
    let words: BagWords

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            group(words.cantrips, powers.cantrips)
            group(words.spells, powers.spells)
            group(words.features, powers.features)
        }
    }

    /// A group with nothing in it is left out.
    @ViewBuilder private func group(_ title: String, _ powers: [PowersView.Power]) -> some View {
        if !powers.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                SheetHeading(text: title)
                ForEach(powers, id: \.key) { power in
                    if let line = power.line {
                        OpeningRow(name: power.name, side: power.side, words: words, identifier: "sheet.power") { OpenedLine(text: line) }
                    } else {
                        // One the table has no words for is a name and nothing to open.
                        RowName(name: power.name, side: power.side)
                    }
                    Rectangle().fill(Theme.rule).frame(height: 1)
                }
            }
        }
    }
}

/// What heads a group of rows on «Лист».
struct SheetHeading: View {
    let text: String

    var body: some View {
        Text(text.uppercased()).font(.caption.weight(.semibold)).kerning(1).foregroundStyle(Theme.ink3).accessibilityAddTraits(.isHeader)
    }
}

/// A row of «Лист» that opens in place: a name with a chevron, and under it what it opens to.
struct OpeningRow<Details: View>: View {
    let name: String
    var side: String?
    var sideColor = Theme.ink2
    let words: BagWords
    let identifier: String
    @ViewBuilder let details: () -> Details
    @State private var open = false

    var body: some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) { open.toggle() }
        } label: {
            HStack(spacing: 8) {
                RowName(name: name, side: side, sideColor: sideColor)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink3)
                    .rotationEffect(.degrees(open ? 90 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressRow)
        .accessibilityValue(open ? words.opened : words.closed)
        .accessibilityIdentifier(identifier)
        if open { details().padding(.bottom, 12).transition(.opacity) }
    }
}

/// A row's name, with a quiet word at its right.
struct RowName: View {
    let name: String
    let side: String?
    var sideColor = Theme.ink2

    var body: some View {
        HStack(spacing: 8) {
            Text(name).font(.callout).multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            if let side { Text(side).font(.footnote).foregroundStyle(sideColor) }
        }
        .frame(maxWidth: .infinity, minHeight: 44)
    }
}

/// A line an opened row shows.
struct OpenedLine: View {
    let text: String

    var body: some View {
        Text(text).font(Typeface.literata(16, relativeTo: .callout)).foregroundStyle(Theme.ink2)
            .fixedSize(horizontal: false, vertical: true)
    }
}
