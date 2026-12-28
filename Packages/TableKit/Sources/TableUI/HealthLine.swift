import Screen
import SwiftUI

/// The hero's health, the dock's first line on every page (design §7.1, decisions 39 and 40): the name,
/// a heart, the system's gauge, "17 of 20" and a row's arrow. The whole line opens «Лист».
struct HealthLine: View {
    let hero: Chrome.Hero
    /// What VoiceOver says a tap does.
    let hint: String
    let open: () -> Void

    /// The line is 28 high; the dock's padding above it and most of the gap under it make its touch
    /// area 44, never the row below.
    static let touch = EdgeInsets(top: 12, leading: 0, bottom: 4, trailing: 0)
    /// Under a finger the line darkens inside the dock's glass, clear of its edge.
    private static let darkens = EdgeInsets(top: 6, leading: -8, bottom: 0, trailing: -8)
    /// Round enough at the top to stand inside the dock's own corners.
    private static let ground = UnevenRoundedRectangle(
        topLeadingRadius: 24, bottomLeadingRadius: 12, bottomTrailingRadius: 12, topTrailingRadius: 24)

    var body: some View {
        Button(action: open) {
            HStack(spacing: 8) {
                Text(hero.name).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink)
                Mark.heart.image.resizable().frame(width: 14, height: 14).foregroundStyle(tint)
                Gauge(value: hero.part) { EmptyView() }
                    .gaugeStyle(.linearCapacity)
                    .tint(tint)
                    .frame(minWidth: 40)
                    .accessibilityHidden(true)
                Text(hero.hpText).font(.footnote).monospacedDigit().foregroundStyle(Theme.ink2).layoutPriority(1)
                Image(systemName: "chevron.forward").font(.caption2.weight(.semibold)).foregroundStyle(Theme.ink3)
            }
            .lineLimit(1)
            .frame(minHeight: 28)
            .padding(Self.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(in: Self.ground, on: .other, inset: Self.darkens, shrinks: false))
        .padding(.top, -Self.touch.top)
        .padding(.bottom, -Self.touch.bottom)
        .accessibilityLabel(hero.spoken)
        .accessibilityHint(hint)
        .accessibilityIdentifier("dock.hero")
    }

    private var tint: Color { hero.low ? Theme.harm : Theme.heal }
}

extension Chrome.Hero {
    /// How much of the bar is full, from 0 to 1.
    var part: Double { hpMax > 0 ? max(0, min(1, hp / hpMax)) : 0 }

    /// "Bren, health: 17 of 20", the line as VoiceOver reads it.
    var spoken: String { "\(name), \(health.lowercased()): \(hpText)" }
}
