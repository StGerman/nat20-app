import ArtCache
import Screen
import SwiftUI

/// Somebody of the place: their portrait as a thick disc that lies on the ground (docs/who-is-where-design.md
/// §3, "People"), its rim in the colour of their side; grey, with a dull rim, once they are down.
struct PlaceToken: View {
    let token: Diorama.Token
    let disc: Oval
    /// How thick the disc shows from here, in points.
    let thick: CGFloat
    /// The mark they mind, as an arrow on the rim.
    let heed: Heed?
    let art: ArtCache?

    /// What the face is drawn at before it is laid down: a token at three times its size is still sharp.
    private static let face: CGFloat = 80

    var body: some View {
        let (wide, high) = (disc.width * 2, disc.height * 2)
        ZStack {
            Ellipse().fill(.black.opacity(0.34)).frame(width: wide * 1.06, height: high * 1.06).blur(radius: 2.5).offset(y: thick + 1.5)
            Ellipse().fill(Theme.ground).frame(width: wide + 3, height: high + 3).offset(y: thick)
            Ellipse().fill(rim).overlay(Ellipse().fill(.black.opacity(0.32))).frame(width: wide, height: high).offset(y: thick)
            ZStack {
                if let heed { HeedArrow(heed: heed, rim: Self.face / 2, color: rim) }
                Circle().fill(Theme.ground).frame(width: Self.face * 1.04, height: Self.face * 1.04)
                Portrait(handle: token.handle, kind: token.kind, name: token.name, size: Self.face, art: art)
                    .grayscale(token.down ? 1 : 0)
                    .overlay(Circle().strokeBorder(rim, lineWidth: token.standing ? 6 : 3))
            }
            .scaleEffect(x: wide / Self.face, y: high / Self.face)
        }
        .frame(width: wide, height: high)
        .opacity(token.gone ? 0.45 : 1)
    }

    private var rim: Color { token.standing ? token.side.rim : Theme.ink3 }
}

extension Diorama.Side {
    /// The player in the accent, their friends in ink, foes in harm, everyone else on a plain line.
    var rim: Color {
        switch self {
        case .you: Theme.accent
        case .friend: Theme.ink
        case .foe: Theme.harm
        case .other: Theme.line
        }
    }
}

/// A name on paper, a foe's behind crossed swords: the side is never told by colour alone.
struct PlaceName: View {
    let words: String
    let color: Color
    let size: CGFloat
    var foe = false

    /// What the swords take in front of a name as tall as `size`.
    static func swords(_ size: CGFloat) -> CGFloat { size + 3 }
    /// The paper on both sides of the words.
    static let paper: CGFloat = 4

    var body: some View {
        HStack(spacing: 3) {
            if foe { Mark.swords.image.resizable().frame(width: size, height: size).foregroundStyle(Theme.harm) }
            Text(words).font(.system(size: size, weight: .semibold)).foregroundStyle(color).fixedSize()
        }
        .padding(.horizontal, Self.paper)
        .frame(height: size * 1.25)
        .background(Theme.ground.opacity(0.84), in: Capsule())
    }
}
