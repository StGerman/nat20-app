import ArtCache
import Scenery
import Screen
import SwiftUI

#if os(iOS)
    private typealias SystemFont = UIFont
#else
    private typealias SystemFont = NSFont
#endif

/// The place from one eye: its picture and, over it, the ring, the tokens, their names and the chips at the edge.
/// The eye and the tokens slide together, and everything else is worked out anew from where they are.
struct PlaceScene: View, Animatable {
    let painter: Painter
    let art: ArtCache?
    let words: PlaceWords
    /// The same people as the yard has them: what each minds, and what VoiceOver says of them.
    let yard: Yard
    let said: [String: String]
    let breeze: Double
    var eye: Eye
    var diorama: Diorama
    @Binding var picked: String?
    /// Where the page's own button stands.
    let button: CGRect
    let go: (GroundSpot) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var still
    /// Names follow the phone's text size (spec E1).
    @ScaledMetric(relativeTo: .caption) private var nameSize: CGFloat = 12.5

    nonisolated var animatableData: PlaceLook {
        get { PlaceLook(eye, diorama.tokens) }
        set { newValue.set(&eye, &diorama.tokens) }
    }

    var body: some View {
        let gives = diorama.gives(from: eye)
        let posted = self.posted
        let names = diorama.names(from: eye, lettering, taken: posted.map(\.box) + [button])
        ZStack(alignment: .topLeading) {
            PlaceGround(
                painter: painter, eye: eye, hour: diorama.hour, darkTheme: scheme == .dark, gone: Gone(gives), breeze: breeze
            )
            .animation(still ? nil : .easeOut(duration: 0.25), value: gives)
            PlaceRing(diorama: diorama, eye: eye, yard: yard, words: words)
            ForEach(diorama.tokens, id: \.handle) { token($0) }
            ForEach(names, id: \.id) { name($0) }
            ringWords(names)
            PlaceChips(posted: posted, words: words, size: nameSize, go: go)
            card
        }
        .frame(width: eye.page.width, height: eye.page.height, alignment: .topLeading)
    }

    private func token(_ token: Diorama.Token) -> some View {
        let disc = eye.disc(token.lies)
        return PlaceToken(
            token: token, disc: disc, thick: 0.42 * cos(eye.pitch) * eye.scale,
            heed: yard.who.first { $0.handle == token.handle }?.heed, art: art
        )
        .contentShape(Ellipse())
        .onTapGesture { picked = picked == token.handle ? nil : token.handle }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(token.side == .you ? "\(token.name), \(words.name(token))" : words.name(token))
        .accessibilityValue(said[token.handle] ?? "")
        .accessibilityAddTraits(.isButton)
        // A list, the nearest first.
        .accessibilitySortPriority(-Double(token.feet))
        .accessibilityIdentifier("where.token.\(token.handle)")
        .position(x: disc.x, y: disc.y)
    }

    // MARK: Words

    private var lettering: Diorama.Lettering {
        let (words, size) = (words, nameSize)
        let asked = diorama.tokens.map { (words.name($0), $0.side == .foe) } + diorama.signs.map { ($0.name, false) }
        let widths = Dictionary(
            asked.map { ($0.0, Self.width($0.0, size) + 2 * PlaceName.paper + ($0.1 ? PlaceName.swords(size) : 0)) }, uniquingKeysWith: max)
        return Diorama.Lettering(size: size, words: { words.name($0) }, width: { widths[$0] ?? 0 })
    }

    private var posted: [Diorama.Posted] {
        let chips = diorama.chips(from: eye)
        guard !chips.isEmpty else { return [] }
        let names = diorama.names(from: eye, lettering, taken: [button])
        return diorama.posted(chips, from: eye, keeps: [button], names: names) {
            PlaceChips.row(Self.width(words.chip($0), nameSize), foe: $0.side == .foe, nameSize)
        }
    }

    private static func width(_ words: String, _ size: CGFloat) -> CGFloat {
        (words as NSString).size(withAttributes: [.font: SystemFont.systemFont(ofSize: size, weight: .semibold)]).width.rounded(.up)
    }

    private func name(_ name: Diorama.Name) -> some View {
        let token = diorama.tokens.first { $0.handle == name.id }
        let color =
            switch token?.side {
            case nil: Theme.ink3
            case .you: Theme.accent
            default: token?.down == true ? Theme.ink2 : Theme.ink
            }
        return PlaceName(words: name.words, color: color, size: nameSize, foe: token?.side == .foe && token?.standing == true)
            .position(x: name.box.midX, y: name.box.midY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder private func ringWords(_ names: [Diorama.Name]) -> some View {
        let size = CGSize(width: Self.width(words.walk, nameSize) + 2 * PlaceName.paper, height: nameSize * 1.25)
        if let at = diorama.ringWords(from: eye, size: size, names: names) {
            PlaceName(words: words.walk, color: Theme.accent, size: nameSize).position(at).allowsHitTesting(false)
        }
    }

    /// Who was tapped: the name, and how far and which way they are.
    @ViewBuilder private var card: some View {
        if let token = diorama.tokens.first(where: { $0.handle == picked }) {
            let disc = eye.disc(token.lies)
            VStack(alignment: .leading, spacing: 2) {
                Text(words.name(token)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                if let said = said[token.handle], !said.isEmpty { Text(said).font(.footnote).foregroundStyle(Theme.ink2) }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .tableGlass(in: RoundedRectangle(cornerRadius: 16))
            .modifier(Beside(disc: disc, room: eye.clear))
            .accessibilityHidden(true)
            .transition(.opacity)
        }
    }
}

/// Above a token, or under it where there is no room, and never past the page's edge.
private struct Beside: ViewModifier {
    let disc: Oval
    let room: CGRect
    @State private var size = CGSize.zero

    func body(content: Content) -> some View {
        let above = disc.y - disc.height - size.height / 2 - 10
        let side = size.width / 2 + 8
        content.frame(maxWidth: 260).fixedSize()
            .onGeometryChange(for: CGSize.self) {
                $0.size
            } action: {
                size = $0
            }
            .position(
                x: min(max(disc.x, side), max(side, room.maxX - side)),
                y: above - size.height / 2 > room.minY ? above : disc.y + disc.height + size.height / 2 + 26)
    }
}
