import Screen
import SwiftUI

/// The hero's health, the dock's first line on every page (design §7.1, decisions 39 and 40): the name,
/// a heart, the system's gauge, "17 of 20" and a row's arrow. The whole line opens «Лист». A blow and a
/// healing move the gauge and the number (decision 56).
struct HealthLine: View {
    let hero: Chrome.Hero
    let shown: HealthShown
    /// What VoiceOver says a tap does.
    let hint: String
    let open: () -> Void
    /// The lost part of a change has drained.
    let drained: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.animationSpeed) private var speed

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
                Mark.heart.image.resizable().frame(width: 14, height: 14).foregroundStyle(hero.low ? Theme.harm : Theme.heal)
                    .animation(speed.motion(0.3, still: still), value: hero.low)
                HealthGauge(part: hero.part, low: hero.low, change: shown.change, number: shown.changes, drained: drained)
                    .frame(minWidth: 40)
                    .accessibilityHidden(true)
                Text(hero.hpText).font(.footnote).monospacedDigit().foregroundStyle(Theme.ink2).layoutPriority(1)
                    .contentTransition(.numericText(value: hero.hp))
                    .animation(shown.change == .none ? nil : speed.motion(0.34, still: still), value: hero.hpText)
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
}

/// The system's gauge, and on it for about a second what a blow took: the bar shortens at once, the lost part
/// stands to be seen and drains. A healing fills the bar. With nothing to move the lost part fades.
private struct HealthGauge: View {
    let part: Double
    let low: Bool
    let change: HealthShown.Change
    let number: Int
    let drained: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.animationSpeed) private var speed
    /// The change whose lost part is on its way out.
    @State private var draining = 0

    var body: some View {
        ZStack {
            gauge(Theme.heal).opacity(low ? 0 : 1)
            gauge(Theme.harm).opacity(low ? 1 : 0)
        }
        .animation(speed.motion(0.3, still: still), value: low)
        .overlay {
            if case .blow(let from) = change {
                let gone = draining == number
                LostPart(from: part, to: gone && moves ? part : from).fill(Theme.harm.opacity(0.4)).opacity(gone && !moves ? 0 : 1)
                    // Another blow while this one drains is another part: the rest of the draining, added to it,
                    // would carry it past the bar and over the number.
                    .id(number)
            }
        }
        .task(id: number) {
            guard case .blow = change else { return }
            try? await Task.sleep(for: .seconds(0.5))
            guard !Task.isCancelled else { return }
            withAnimation(speed.motion(0.4, still: still) ?? .easeOut(duration: 0.2)) {
                draining = number
            } completion: {
                drained(number)
            }
        }
    }

    private var moves: Bool { speed.motion(1, still: still) != nil }

    private func gauge(_ tint: Color) -> some View {
        Gauge(value: part) { EmptyView() }
            .gaugeStyle(.linearCapacity)
            .tint(tint)
            .animation(change == .healing ? speed.motion(0.5, still: still) : nil, value: part)
    }
}

/// The stretch of the bar between where it stands and where it stood, its left end hugging the fill's round one.
struct LostPart: Shape {
    var from: Double
    var to: Double

    var animatableData: Double {
        get { to }
        set { to = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard to > from else { return Path() }
        return bar(to, rect).subtracting(bar(from, rect))
    }

    private func bar(_ part: Double, _ rect: CGRect) -> Path {
        Capsule().path(in: CGRect(x: rect.minX, y: rect.minY, width: rect.width * part, height: rect.height))
    }
}

extension Chrome.Hero {
    /// How much of the bar is full, from 0 to 1.
    var part: Double { hpMax > 0 ? max(0, min(1, hp / hpMax)) : 0 }

    /// "Bren, health: 17 of 20", the line as VoiceOver reads it.
    var spoken: String { "\(name), \(health.lowercased()): \(hpText)" }
}
