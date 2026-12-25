import ArtCache
import Screen
import SwiftUI

/// A new place's picture, full width, its name lettered on it; the title page when the picture does
/// not come (spec E2): never an empty frame.
struct Opener: View {
    let name: String
    let picture: PlacePicture?
    let look: String?
    let art: ArtCache?
    @State private var image: CGImage?
    @Environment(\.artAsk) private var ask

    /// The title page, when the place has no picture: a rule, the name large, room around it.
    private var titlePage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Rectangle().fill(Theme.accent).frame(width: 36, height: 2)
            Text(name).font(Typeface.place).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            if let look { Text(look).font(Typeface.line).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 28)
        .padding(.bottom, 8)
        .accessibilityAddTraits(.isHeader)
    }

    var body: some View {
        Group {
            if let image {
                plate(image)
            } else {
                titlePage
            }
        }
        .task(id: "\(picture?.art ?? "")#\(ask)") {
            guard let art, let path = picture?.art, image == nil else { return }
            image = try? await art.image(path, pixels: ArtAhead.openerPixels)
        }
    }

    /// Full bleed: the picture cropped around its focus, min(4:3 of the width, 70% of the screen) high,
    /// a scrim, the name in white at the bottom left (design §7.2).
    private func plate(_ image: CGImage) -> some View {
        GeometryReader { space in
            let height = space.size.height
            let scale = max(space.size.width / CGFloat(image.width), height / CGFloat(image.height))
            let (width, tall) = (CGFloat(image.width) * scale, CGFloat(image.height) * scale)
            let x = min(0, max(space.size.width - width, space.size.width / 2 - width * (picture?.focusX ?? 0.5)))
            let y = min(0, max(height - tall, height / 2 - tall * (picture?.focusY ?? 0.5)))
            ZStack(alignment: .bottomLeading) {
                Image(decorative: image, scale: 1).resizable().frame(width: width, height: tall).offset(x: x, y: y)
                    .frame(width: space.size.width, height: height, alignment: .topLeading)
                    .visualEffect { content, proxy in
                        // Parallax: half speed as the story scrolls up; pulled down, the picture stretches
                        // from its bottom edge to fill the room above it.
                        let top = proxy.frame(in: .scrollView(axis: .vertical)).minY
                        let stretch = top > 0 ? 1 + top / max(proxy.size.height, 1) : 1
                        return content.offset(y: top < 0 ? -top / 2 : 0).scaleEffect(stretch, anchor: .bottom)
                    }
                    // Clipped at the sides and the bottom only, so a stretch can rise above the plate.
                    .mask(Rectangle().padding(.top, -2_000))
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                Text(name).font(Typeface.place).foregroundStyle(.white).padding(20)
            }
        }
        .aspectRatio(4 / 3, contentMode: .fit)
        .frame(maxHeight: 560)
        .padding(.horizontal, -24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, picture?.shows].compactMap(\.self).joined(separator: ". "))
        .accessibilityAddTraits(.isHeader)
    }
}
