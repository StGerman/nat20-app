import ArtCache
import Screen
import SwiftUI

/// Who is away, each a strip under the place's name (nat20-table CON-163, the canvas page Gone and changed):
/// they have no place on the map, and a face with the table's line says that they may come back.
struct AwayStrips: View {
    let away: [Away]
    /// Where the top bar ends, in the window.
    let top: CGFloat
    let art: ArtCache?

    /// What one strip takes of the page, with the gap over it.
    static let room: CGFloat = 52

    var body: some View {
        GeometryReader { space in
            VStack(alignment: .leading, spacing: 8) { ForEach(away, id: \.handle) { strip($0) } }
                .padding(.leading, 12)
                .padding(.top, max(0, top - space.frame(in: .global).minY) + 8)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityElement(children: .contain)
    }

    private func strip(_ one: Away) -> some View {
        HStack(spacing: 8) {
            Portrait(handle: one.handle, kind: one.kind, name: one.line, size: 32, art: art)
                .overlay(Circle().strokeBorder(one.foe ? Theme.harm : Theme.ink, lineWidth: 2))
            if one.foe { Mark.swords.image.resizable().frame(width: 13, height: 13).foregroundStyle(Theme.harm) }
            Text(one.line).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.leading, 6).padding(.trailing, 14)
        .frame(height: Self.room - 8)
        .tableGlass(in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(one.line)
        .accessibilityIdentifier("where.away.\(one.handle)")
    }
}
