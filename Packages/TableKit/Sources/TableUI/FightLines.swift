import ArtCache
import Screen
import SwiftUI

/// One move of a fight turn, a whole line 48 high (design §7.1, variant F): the mark for its kind in
/// a circle, the move's name with its cost under it, and at the right whom it is aimed at, the target's
/// face and name with the walk under them when it is out of reach; a move that opens a pick of targets
/// has the row's arrow there instead. A move aimed at a thing on the ground shows the thing's name there.
struct FightLine: View {
    let move: Chrome.Move
    /// How the one a healing line is for stands, under their name in harm.
    var band: String?
    let art: ArtCache?
    let action: () -> Void

    var body: some View {
        let label = MoveLabel(move.label)
        Button(action: action) {
            HStack(spacing: 10) {
                Mark.move(move.moveKind, heals: move.moveHeals).image.resizable().frame(width: 16, height: 16)
                    .frame(width: 30, height: 30).background(Theme.fill2, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(move.moveName ?? label.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    // What is left of a limited move stands in place of its cost (decision 33).
                    if let under = move.usesLeft ?? move.cost { Text(under).font(.caption).foregroundStyle(Theme.ink2).lineLimit(1) }
                }
                Spacer(minLength: 6)
                target(label)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 10)
            .frame(height: 48)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(in: RoundedRectangle(cornerRadius: 16)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [move.moveName ?? label.title, move.targetName ?? label.target, band, label.note, move.usesLeft ?? move.cost].compactMap(\.self)
                .joined(
                    separator: ", "))
    }

    @ViewBuilder private func target(_ label: MoveLabel) -> some View {
        if let handle = move.targetHandle {
            VStack(alignment: .trailing, spacing: 1) {
                HStack(spacing: 5) {
                    Portrait(handle: handle, name: move.targetName ?? label.target ?? "", size: 20, art: art)
                    Text(move.targetName ?? label.target ?? "").font(.caption.weight(.semibold)).lineLimit(1)
                }
                if let band { Text(band).font(.caption2.weight(.semibold)).foregroundStyle(Theme.harm) }
                // The table's own walk word, from its label, when the target is out of reach.
                if move.targetInReach == false, let walk = label.note {
                    HStack(spacing: 3) {
                        Mark.footprints.image.resizable().frame(width: 11, height: 11)
                        Text(walk).font(.caption2)
                    }
                    .foregroundStyle(Theme.ink2)
                }
            }
        } else if let thing = label.target {
            // A thing, not a creature (Pick up, «Поднять → сабля»): its name where a face and name
            // stand, and the walk under it when it lies out of reach.
            VStack(alignment: .trailing, spacing: 1) {
                Text(thing).font(.caption.weight(.semibold)).lineLimit(1)
                if let walk = label.note {
                    HStack(spacing: 3) {
                        Mark.footprints.image.resizable().frame(width: 11, height: 11)
                        Text(walk).font(.caption2)
                    }
                    .foregroundStyle(Theme.ink2)
                }
            }
        } else if move.opensPick {
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink3)
        }
    }
}

/// "What else" and "End turn" as two quiet halves of one row; "End turn" keeps the right half when the
/// table has nothing more to show, so it never moves under the thumb. Lit, it fills with the accent where it
/// stands (decision 57).
struct FightHalves: View {
    let more: String?
    let endTurn: Chrome.Move?
    var lit = false
    let openMore: () -> Void
    let end: (Int) -> Void
    /// `lit`, a moment later: the player sees it fill, also when the dock opens with it.
    @State private var filled = false
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.animationSpeed) private var speed

    var body: some View {
        HStack(spacing: 6) {
            if let more {
                half(more, mark: .ellipsis, action: openMore)
            } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
            if let endTurn {
                half(endTurn.label, mark: .hourglass, filled: filled) { end(endTurn.number) }
                    .onChange(of: lit, initial: true) {
                        withAnimation(speed.motion(0.35, still: still)) { filled = lit }
                    }
            } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
    }

    private func half(_ word: String, mark: Mark, filled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                mark.image.resizable().frame(width: 15, height: 15)
                Text(word).font(.subheadline).lineLimit(1)
            }
            .foregroundStyle(filled ? Theme.onAccent : Theme.ink2)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(Theme.accent.opacity(filled ? 1 : 0), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.rule).opacity(filled ? 0 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(in: RoundedRectangle(cornerRadius: 14), on: .other))
    }
}
