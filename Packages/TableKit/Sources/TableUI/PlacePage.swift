import ArtCache
import Scenery
import Screen
import SwiftUI

/// "Who's where" over a place that has a model (docs/who-is-where-design.md §3): it opens on the player and
/// whoever stands near, a finger moves over it, two go closer or farther, a double tap brings it back, and the
/// button changes between the view from the side and the one from above.
struct PlacePage: View {
    let yard: Yard
    let diorama: Diorama
    let painter: Painter
    @Bindable var place: PlaceModel
    let language: String
    let art: ArtCache?
    /// Where the top bar ends and the dock begins, in the window.
    let bars: (top: CGFloat, dock: CGFloat)

    /// Where the page looks from, once it has; its bars and its side are always those of now.
    @State private var stood: Eye?
    /// The player moved the view: it stays where they put it.
    @State private var moved = false
    /// The view as it was when the fingers came down.
    @State private var held: Eye?
    @State private var picked: String?
    /// How long the wind has blown: it blows while somebody walks (rule W8).
    @State private var breeze = 0.0
    /// How wide the button is, with the words it has.
    @State private var wide = 120.0
    @Environment(\.animationSpeed) private var speed
    @Environment(\.accessibilityReduceMotion) private var still

    private var words: PlaceWords { PlaceWords(language) }

    var body: some View {
        GeometryReader { space in
            let room = Room(space, bars)
            let eye = eye(room)
            PlaceScene(
                painter: painter, art: art, words: words, yard: yard, said: said, breeze: breeze, eye: eye, diorama: diorama,
                picked: $picked, button: stands(eye), go: { go(to: $0, eye) }
            )
            // Under Reduce Motion the two views change over by fading.
            .id(still && place.fromAbove).transition(.opacity)
            .contentShape(Rectangle())
            .modifier(Hands(eye: eye, frame: diorama.frame, went: went, pinched: pinched, lifted: lifted))
            .onTapGesture(count: 2) { back(room) }
            .onTapGesture { picked = nil }
            .overlay(alignment: .topLeading) { button.offset(x: stands(eye).minX, y: stands(eye).minY) }
            .onChange(of: room, initial: true) { follow(room, walked: false) }
            .onChange(of: diorama) { follow(room, walked: true) }
        }
        // The page's whole height, under the top bar and the dock.
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("where.place")
    }

    // MARK: Where it looks from

    /// The page and the bars over it.
    private struct Room: Equatable {
        var page: CGSize
        var top = 0.0
        var dock = 0.0

        init(_ space: GeometryProxy, _ bars: (top: CGFloat, dock: CGFloat)) {
            page = space.size
            let here = space.frame(in: .global)
            guard bars.dock > 0 else { return }
            (top, dock) = (max(0, bars.top - here.minY), max(0, here.maxY - bars.dock))
        }
    }

    private func opening(_ room: Room) -> Eye { diorama.opening(room.page, top: room.top, dock: room.dock, side: place.fromAbove ? 0 : 1) }

    private func eye(_ room: Room) -> Eye {
        guard var eye = stood else { return opening(room) }
        (eye.page, eye.top, eye.dock, eye.side) = (room.page, room.top, room.dock, place.fromAbove ? 0 : 1)
        return eye
    }

    /// Somebody moved, or the bars did: the view goes along only when one of those it opened on is no longer whole
    /// in it, and never once the player has moved it.
    private func follow(_ room: Room, walked: Bool) {
        if stood == nil || (!moved && !diorama.holds(eye(room))) {
            withAnimation(stood == nil ? nil : slide) { stood = opening(room) }
        }
        guard walked, !still, speed != .atOnce else { return }
        withAnimation(.linear(duration: 1.2)) { breeze += 1.2 }
    }

    private var slide: Animation? { speed.motion(0.9, still: still) }

    // MARK: Hands

    private func look(_ eye: Eye, _ animation: Animation? = nil) {
        moved = true
        withAnimation(animation) { stood = eye }
    }

    private func went(_ eye: Eye, _ from: CGPoint, _ to: CGPoint) {
        let was = held ?? eye
        held = was
        look(was.dragged(from: from, to: to, inside: diorama.frame))
    }

    private func pinched(_ eye: Eye, _ pinch: MagnifyGesture.Value) {
        let was = held ?? eye
        held = was
        look(was.pinched(by: pinch.magnification, around: pinch.startLocation, inside: diorama.frame))
    }

    /// The place goes on a little after the finger.
    private func lifted(_ eye: Eye, _ at: CGPoint, _ speed: CGPoint) {
        held = nil
        guard !still, hypot(speed.x, speed.y) > 120 else { return }
        let to = CGPoint(x: at.x + speed.x * 0.16, y: at.y + speed.y * 0.16)
        look(eye.dragged(from: at, to: to, inside: diorama.frame), .easeOut(duration: 0.45))
    }

    private func go(to spot: GroundSpot, _ eye: Eye) { look(eye.looking(at: spot, inside: diorama.frame), slide) }

    private func back(_ room: Room) {
        moved = false
        withAnimation(slide) { stood = opening(room) }
    }

    /// The button's place, at the bottom right over the dock.
    private func stands(_ eye: Eye) -> CGRect {
        CGRect(x: eye.page.width - 12 - wide, y: eye.clear.maxY - 52, width: wide, height: 44)
    }

    private var button: some View {
        Button {
            withAnimation(still ? .easeInOut(duration: 0.3) : speed.time(0.75).map { .linear(duration: $0) }) { place.fromAbove.toggle() }
        } label: {
            Text(place.fromAbove ? words.fromSide : words.fromAbove).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                .padding(.horizontal, 14).frame(height: 44)
        }
        .glassButton(in: Capsule())
        .onGeometryChange(for: CGFloat.self) {
            $0.size.width
        } action: {
            wide = $0
        }
        .accessibilityIdentifier("where.view")
    }

    /// How far and which way each one is, and what they mind: the card's line and VoiceOver's.
    private var said: [String: String] {
        let table = words.table
        return Dictionary(
            ([yard.me] + yard.who).map { ($0.handle, table.onTheYard($0, from: yard.me, reach: yard.walk)) },
            uniquingKeysWith: { one, _ in one })
    }
}

/// One finger moves over the place and two go closer or farther.
private struct Hands: ViewModifier {
    let eye: Eye
    let frame: GroundFrame
    /// Where the finger came down and where it is.
    let went: (Eye, _ from: CGPoint, _ to: CGPoint) -> Void
    let pinched: (Eye, MagnifyGesture.Value) -> Void
    let lifted: (Eye, _ at: CGPoint, _ speed: CGPoint) -> Void

    func body(content: Content) -> some View {
        content
            #if os(iOS)
                .gesture(PlacePan(moves: { eye.moves($0, inside: frame) }, went: { went(eye, $0, $1) }, lifted: { lifted(eye, $0, $1) }))
            #else
                .gesture(
                    DragGesture(minimumDistance: 3).onChanged { went(eye, $0.startLocation, $0.location) }
                        .onEnded { lifted(eye, $0.location, CGPoint(x: $0.velocity.width, y: $0.velocity.height)) }
                )
            #endif
            .simultaneousGesture(MagnifyGesture().onChanged { pinched(eye, $0) }.onEnded { _ in lifted(eye, .zero, .zero) })
    }
}
