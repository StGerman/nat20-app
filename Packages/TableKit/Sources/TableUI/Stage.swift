import Screen
import SwiftUI

/// The player's own roll, once per roll id (design §8.1, decisions 55 and 61): the die turns on a tile of the
/// dock's own glass that tears off the dock, stops on the engine's number, stands to be read and melts with
/// its glass (`settle`). The number is in hand before the first turn and never the app's own (Rule 4).
/// It lies over the dock, inside the dock's glass container, so that the two are one drop when they touch.
struct Stage: View {
    static let tile: CGFloat = 176

    let screen: Screen
    let state: TableViewState
    let settle: (String) -> Void
    /// The dock's height as it stands, and how far over its foot the middle of the page is.
    let dock: CGFloat
    let middle: CGFloat
    /// On the tile; still there while it melts.
    @State private var token: RollToken?
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.animationSpeed) private var speed
    @Environment(\.dieInPlace) private var inPlace

    private var staged: RollToken? { screen.view.stage.flatMap { screen.view.rolls[$0] } }

    var body: some View {
        ZStack(alignment: .bottom) {
            if let token {
                DieTile(token: token, dock: dock, middle: middle, moves: moves, tears: moves && !inPlace) {
                    state.dieStopped(on: token.id)
                } done: {
                    withAnimation(melting) { self.token = nil }
                    settle(token.id)
                }
                .id(token.id)
                .transition(.asymmetric(insertion: way, removal: moves ? .scale(scale: 11.0 / 12).combined(with: .opacity) : .opacity))
            }
        }
        .onChange(of: staged?.id, initial: true) {
            // The last one melts where it stands, and the new one starts its own tile.
            withAnimation(melting) { token = staged }
        }
    }

    private var moves: Bool { !still && speed != .atOnce }
    private var way: AnyTransition { moves && !inPlace ? .identity : .opacity }
    private var melting: Animation { moves ? .easeIn(duration: speed.time(0.28) ?? 0.28) : .fieldFade }
}

/// The tile and what turns on it. A tap stops the die at once on the same number, a second one clears it.
private struct DieTile: View {
    let token: RollToken
    let dock: CGFloat
    let middle: CGFloat
    /// The die turns; else it stands on its face from the start.
    let moves: Bool
    /// The tile comes out of the dock's top edge; else it is at its place from the start.
    let tears: Bool
    let stopped: () -> Void
    let done: () -> Void
    @State private var risen = false
    @State private var left = 1.0
    @State private var landed = false
    @State private var taps = 0
    /// The dock's top edge as it stood when the drop left it.
    @State private var from: CGFloat?
    @Environment(\.animationSpeed) private var speed

    private static let drop: CGFloat = 44

    private var dice: [Double] { token.d20.isEmpty ? [token.total] : token.d20 }
    private var die: CGFloat { dice.count == 1 ? 150 : 128 }
    private var up: Bool { risen || !tears }
    private var width: CGFloat { max(Stage.tile, CGFloat(dice.count) * (die + 8) + 24) }
    private var height: CGFloat { up ? Stage.tile : Self.drop }
    /// The tile's middle over the dock's foot: inside the dock under its top edge, then at the page's middle.
    private var centre: CGFloat { up ? middle : max(Self.drop / 2, (from ?? dock) - Self.drop / 2) }

    var body: some View {
        Button {
            taps += 1
        } label: {
            HStack(spacing: 8) {
                ForEach(Array(dice.enumerated()), id: \.offset) { place, number in
                    D20View(number: number, left: left, stopped: landed, counts: place == counting, size: die)
                }
            }
            .fixedSize()
            .scaleEffect(up ? 1 : Self.drop / Stage.tile)
            .opacity(up ? 1 : 0)
            .frame(width: up ? width : Self.drop, height: height)
        }
        .buttonStyle(BareStyle())
        .tableGlass(in: RoundedRectangle(cornerRadius: up ? 40 : Self.drop / 2))
        .glassEffectTransition(.materialize)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dice.map { $0.formatted(.number.grouping(.never)) }.joined(separator: " · "))
        .accessibilityIdentifier("stage")
        .offset(y: height / 2 - centre)
        .task(id: taps) { await play() }
    }

    /// Which of the dice the engine kept; the only one where there is one.
    private var counting: Int { dice.firstIndex { $0 == token.kept } ?? 0 }

    private func play() async {
        if taps == 0, moves {
            from = dock
            let time = speed.time(0.8) ?? 0
            if tears { withAnimation(.spring(response: speed.time(0.52) ?? 0.52, dampingFraction: 0.8)) { risen = true } }
            withAnimation(.linear(duration: time)) { left = 0 }
            guard await wait(time) else { return }
        }
        // The second tap, or the one after the die has stopped by itself, clears the tile.
        if taps == 0 || !landed {
            landed = true
            stopped()
            guard await wait(moves ? 1 : 1.4) else { return }
        }
        done()
    }

    /// False when a tap or another roll came meanwhile: they go on from there.
    private func wait(_ seconds: Double) async -> Bool {
        do { try await Task.sleep(for: .seconds(seconds)) } catch { return false }
        return true
    }
}
