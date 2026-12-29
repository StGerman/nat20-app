import ArtCache
import SwiftUI

/// The book's title page (Table link T2, Stas 2026-12-05): the chapter page's centred block where the
/// chapter's stands — the company's quill with its drop of ink, "Fine Print", the hairline, the told
/// line — and what the page offers at its foot. The hairline rests plain; while the phone is busy
/// (starting, reaching the table) the accent draws along it from the middle. Reduce Motion: it rests.
/// A made hero's own title page (the arrivals book, signed) has the hero's doodle where the quill is.
public struct TitlePage<Foot: View>: View {
    let name: String
    let line: String
    let busy: Bool
    let doodle: String?
    let art: ArtCache?
    let foot: Foot

    public init(name: String, line: String, busy: Bool = false, @ViewBuilder foot: () -> Foot) {
        (self.name, self.line, self.busy, self.foot) = (name, line, busy, foot())
        (doodle, art) = (nil, nil)
    }

    /// The title page of a made hero: `doodle` is the art path of the hero's figure for the colour scheme.
    public init(name: String, line: String, doodle: String?, art: ArtCache?, @ViewBuilder foot: () -> Foot) {
        (self.name, self.line, busy, self.foot) = (name, line, false, foot())
        (self.doodle, self.art) = (doodle, art)
    }

    public var body: some View {
        VStack(spacing: 0) {
            TitleHead(name: name, line: line, busy: busy) { TitleMark(doodle: doodle, art: art) }
                .padding(.horizontal, 32)
                .padding(.top, 118)
            Spacer(minLength: 24)
            foot
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.ground.ignoresSafeArea())
    }
}

/// The centred block of a title page: what stands over the name, the name, the hairline and the told line.
struct TitleHead<Above: View>: View {
    let name: String
    let line: String
    let busy: Bool
    var font = Typeface.title
    @ViewBuilder let above: Above
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    var body: some View {
        VStack(spacing: 20) {
            above
            Text(name).font(font).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            hairline
            Text(line).font(Typeface.line).foregroundStyle(Theme.ink2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("link.line")
        }
    }

    /// The rule, and the accent growing from its middle and back while the phone is busy.
    private var hairline: some View {
        Rectangle().fill(Theme.rule).frame(height: 1.5)
            .overlay {
                if busy && !reduceMotion {
                    Rectangle().fill(Theme.accent)
                        .scaleEffect(x: drawn ? 1 : 0.02, y: 1, anchor: .center)
                        .onAppear {
                            drawn = false
                            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { drawn = true }
                        }
                        .onDisappear { drawn = false }
                }
            }
            .accessibilityHidden(true)
    }
}

/// What stands over the name: the company's quill, or the made hero's doodle once it is in hand. While
/// a doodle is on its way its place is kept empty, so the quill never flashes before it; the quill
/// comes only when the doodle cannot be had.
private struct TitleMark: View {
    let doodle: String?
    let art: ArtCache?
    @State private var image: CGImage?
    @State private var missing = false

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFit().frame(height: 132)
                    .accessibilityIdentifier("title.doodle")
            } else if doodle == nil || missing {
                Image("quill", bundle: .module).resizable().scaledToFit().frame(height: 112)
            } else {
                Color.clear.frame(height: 132)
            }
        }
        .accessibilityHidden(true)
        .task(id: doodle) {
            (image, missing) = (nil, false)
            guard let doodle else { return }
            guard let art else { return missing = true }
            let fetched = try? await art.image(doodle, pixels: ArtAhead.drawingPixels)
            // The cache finishes a fetch even for a task that was cancelled (the colour scheme turned):
            // that one must not put the other theme's figure over the new one.
            if Task.isCancelled { return }
            if let fetched { image = fetched } else { missing = true }
        }
    }
}

/// The head of a story the player left (nat20-table `docs/design/your-stories-design.md`): the title page's
/// block with the drawing of the last place over the name, or the quill when there is none.
public struct StoryHead: View {
    let name: String
    let line: String
    let busy: Bool
    let drawing: CGImage?

    public init(name: String, line: String, busy: Bool, drawing: CGImage?) {
        (self.name, self.line, self.busy, self.drawing) = (name, line, busy, drawing)
    }

    public var body: some View {
        TitleHead(name: name, line: line, busy: busy, font: Typeface.titleSmall) {
            Group {
                if let drawing {
                    Image(decorative: drawing, scale: 1).resizable().scaledToFit()
                } else {
                    Image("quill", bundle: .module).resizable().scaledToFit()
                }
            }
            .frame(height: 124)
            .accessibilityHidden(true)
        }
    }
}
