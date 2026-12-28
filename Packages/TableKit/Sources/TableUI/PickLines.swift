import ArtCache
import Screen
import SwiftUI

/// The head of every pick: the way back at the top left, never the last line of the list, and the
/// pick's title beside it (design §7.1, decision 37).
struct PickHead: View {
    let back: String
    let title: String?
    let action: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: action) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left").font(.footnote.weight(.semibold))
                    Text(back).font(.subheadline.weight(.semibold)).lineLimit(1)
                }
                .foregroundStyle(Theme.ink)
                .padding(.leading, 10).padding(.trailing, 14)
                .frame(minHeight: 44)
                .background(Theme.fill, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(PressStyle(in: Capsule()))
            .fixedSize()
            .accessibilityIdentifier("dock.back")
            if let title {
                Text(title).font(Typeface.narration.weight(.semibold)).foregroundStyle(Theme.ink)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }
}

/// One line of the "Go" pick: the purpose's mark or the face it leads to, its name with the table's
/// line under it, and at the right how the walk gets there, or the faces and the arrow of a purpose
/// that opens its places.
struct GoLine: View {
    let move: Chrome.Move
    let going: Chrome.Going
    let art: ArtCache?
    let action: () -> Void

    private var name: String { move.moveName ?? move.label }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                lead
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    if let under = going.under {
                        Text(under).font(.caption).foregroundStyle(Theme.ink2).lineLimit(2).multilineTextAlignment(.leading)
                    }
                }
                .layoutPriority(1)
                Spacer(minLength: 6)
                trail
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(minHeight: 54)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(in: RoundedRectangle(cornerRadius: 16)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, going.under, going.reachLine].compactMap(\.self).joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("dock.go.\(move.number)")
    }

    /// The face of the one creature the line leads to, else the purpose's mark.
    @ViewBuilder private var lead: some View {
        if let handle = move.targetHandle {
            Portrait(handle: handle, name: going.faces.first?.name ?? name, size: 30, art: art)
        } else {
            Mark.going(going.purpose).image.resizable().frame(width: 16, height: 16)
                .frame(width: 30, height: 30).background(Theme.fill2, in: Circle())
        }
    }

    @ViewBuilder private var trail: some View {
        if let line = going.reachLine {
            HStack(spacing: 4) {
                if let mark = reachMark { mark.image.resizable().frame(width: 12, height: 12) }
                Text(line).font(.caption.weight(.medium)).lineLimit(2).multilineTextAlignment(.trailing)
            }
            .foregroundStyle(going.reach == "on_foot" ? Theme.heal : Theme.ink2)
        } else if move.opensPick {
            HStack(spacing: 6) {
                HStack(spacing: -7) {
                    ForEach(going.faces.prefix(4), id: \.handle) { face in
                        Portrait(handle: face.handle, name: face.name, size: 22, art: art)
                    }
                }
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink3)
            }
        }
    }

    private var reachMark: Mark? {
        switch going.reach {
        case "on_foot": .check
        case "running": .zap
        default: nil
        }
    }
}
