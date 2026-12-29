import Screen
import SwiftUI

/// The player's own roll, once per roll id (design §8.1, decisions 55 and 61): the die turns on a tile of the
/// dock's own glass that tears off the dock, stops on the engine's number, stands to be read and melts with
/// its glass (`settle`). The number is in hand before the first turn and never the app's own (Rule 4).
/// It lies over the dock, inside the dock's glass container, so that the two are one drop when they touch.
struct Stage: View {
    nonisolated static let tile: CGFloat = 176

    let screen: Screen
    let state: TableViewState
    let settle: (String) -> Void
    /// The dock's height as it stands, and the page's from the dock's foot to the bar at its top.
    let dock: CGFloat
    let page: CGFloat
    /// On the tile; still there while it melts.
    @State private var token: RollToken?
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.animationSpeed) private var speed
    @Environment(\.dieInPlace) private var inPlace

    private var staged: RollToken? { screen.view.stage.flatMap { screen.view.rolls[$0] } }

    var body: some View {
        ZStack(alignment: .bottom) {
            if let token {
                DieTile(state: state, token: token, dock: dock, page: page, moves: moves, tears: moves && !inPlace) {
                    state.dieStopped(on: token, early: $0)
                } done: {
                    withAnimation(melting) { self.token = nil }
                    settle(token.id)
                }
                .id(token.id)
                .transition(.asymmetric(insertion: way, removal: moves ? .scale(scale: 11.0 / 12).combined(with: .opacity) : .opacity))
            }
        }
        .onChange(of: staged?.id, initial: true) {
            state.tileRoll = staged?.id
            // The last one melts where it stands, and the new one starts its own tile.
            // Torn off, a tile is there at once, inside the dock: brought in with an animation, its glass would
            // still be fading in when it is already at its place, and nothing would be seen to leave the dock.
            if moves, !inPlace, token == nil { token = staged } else { withAnimation(melting) { token = staged } }
        }
    }

    /// Where the tile stands, its middle over the dock's foot: the middle of the page, or higher over a tall dock,
    /// since two pieces of glass nearer than the container's spacing run together. It never goes under the top bar.
    nonisolated static func place(dock: CGFloat, page: CGFloat) -> CGFloat {
        let clear = dock + OneGlass.spacing + 8 + tile / 2
        return max(page / 2, min(clear, page - tile / 2 - 8))
    }

    private var moves: Bool { !still && speed != .atOnce }
    private var way: AnyTransition { moves && !inPlace ? .identity : .opacity }
    private var melting: Animation { moves ? .easeIn(duration: speed.time(0.28) ?? 0.28) : .fieldFade }
}

/// The stage under Reduce Transparency, on the page and not on the dock: there is no glass to share, and the
/// system lays solid paper under the whole bar, up to the tile's top, so the story would be gone behind it.
struct SolidStage: View {
    let screen: Screen
    let state: TableViewState
    let settle: (String) -> Void
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        if solid {
            GeometryReader { page in
                Stage(
                    screen: screen, state: state, settle: settle, dock: state.dockBottom - state.dockTop,
                    page: state.dockBottom - state.topBarBottom
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, page.frame(in: .global).maxY - state.dockBottom)
            }
        }
    }
}

/// The finger's way to the tile. The bar at the foot takes touches only inside its own bounds, and the tile
/// stands over them, so the page above takes them for it. The tile itself stays the screen reader's button.
struct TileTouch: View {
    let state: TableViewState

    var body: some View {
        GeometryReader { page in
            if let tile = state.tile {
                let corner = page.frame(in: .global).origin
                Color.clear.contentShape(Rectangle())
                    .frame(width: tile.width, height: tile.height)
                    .onTapGesture { state.tileTaps += 1 }
                    .position(x: tile.midX - corner.x, y: tile.midY - corner.y)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The tile and what turns on it. A tap stops the die at once on the same number, a second one clears it.
private struct DieTile: View {
    let state: TableViewState
    let token: RollToken
    let dock: CGFloat
    let page: CGFloat
    /// The die turns; else it stands on its face from the start.
    let moves: Bool
    /// The tile comes out of the dock's top edge; else it is at its place from the start.
    let tears: Bool
    /// The die stands on its face; true when a tap stopped it before its time.
    let stopped: (Bool) -> Void
    let done: () -> Void
    @State private var risen = false
    @State private var left = 1.0
    @State private var landed = false
    @State private var taps = 0
    /// The dock's top edge as it stood when the drop left it.
    @State private var from: CGFloat?
    @Environment(\.animationSpeed) private var speed
    @Environment(\.momentsHold) private var holds

    private static let drop: CGFloat = 44

    /// The one a finger means: the tile before it may still be melting.
    private var touched: Bool { state.tileRoll == token.id }
    private var dice: [Double] { token.d20.isEmpty ? [token.total] : token.d20 }
    private var die: CGFloat { dice.count == 1 ? 150 : 128 }
    private var up: Bool { risen || !tears }
    private var width: CGFloat { max(Stage.tile, CGFloat(dice.count) * (die + 8) + 24) }
    private var height: CGFloat { up ? Stage.tile : Self.drop }
    /// The tile's middle over the dock's foot: inside the dock under its top edge, then at its place.
    private var centre: CGFloat { up ? Stage.place(dock: dock, page: page) : max(Self.drop / 2, (from ?? dock) - Self.drop / 2) }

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
        .accessibilityLabel(dice.map { $0.formatted(.number.grouping(.never)) }.joined(separator: " · "))
        .accessibilityIdentifier("stage")
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            if touched { state.tile = $0 }
        }
        .offset(y: height / 2 - centre)
        // A dock that grows under the standing tile moves it on, and does not make it jump.
        .animation(moves ? .fieldSpring : nil, value: Stage.place(dock: dock, page: page))
        .onChange(of: state.tileTaps) { if touched { taps += 1 } }
        .onDisappear { if touched || state.tileRoll == nil { state.tile = nil } }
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
            state.dieRolls(for: time)
            guard await wait(time) else { return }
        }
        // The second tap, or the one after the die has stopped by itself, clears the tile.
        if taps == 0 || !landed {
            landed = true
            // Where nothing moves, only the die's last knock is heard.
            if !moves { state.dieRolls(for: 0) }
            stopped(taps > 0)
            guard await wait(holds ? 3600 : moves ? 1 : 1.4) else { return }
        }
        done()
    }

    /// False when a tap or another roll came meanwhile: they go on from there.
    private func wait(_ seconds: Double) async -> Bool {
        do { try await Task.sleep(for: .seconds(seconds)) } catch { return false }
        return true
    }
}
