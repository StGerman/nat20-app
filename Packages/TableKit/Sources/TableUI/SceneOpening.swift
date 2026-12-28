import ArtCache
import Screen
import SwiftUI

/// How long a new place holds the page (scene opening J, Stas 2026-12-05): until its pictures are in,
/// never less than half a second and never more than one and a half.
enum OpeningHold {
    static let least: Duration = .milliseconds(500)
    static let most: Duration = .milliseconds(1_500)

    /// The time the page holds when the pictures were in after `ready` (nil: not in by the cap).
    static func hold(ready: Duration?) -> Duration {
        min(max(ready ?? most, least), most)
    }
}

/// A new place as it opens: its name, the look line, and how much of what it shows has come.
public struct Opening: Equatable {
    let id: Int
    let name: String
    let look: String?
    var drawing: PlaceDrawing?
    var progress: Double = 0
}

/// "The page turns" (boards Q, R, S): the place takes the whole story page for a beat, centred: its
/// drawing for the colour scheme (up to 132 points high), the name large, a hairline the accent draws
/// along from the middle as the pictures arrive, the look line under that; then the scene. No drawing,
/// or it does not load: the name, hairline and look alone. Reduce Motion: no drawing of the hairline.
struct SceneOpeningPage: View {
    let opening: Opening
    let art: ArtCache?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            if let drawing = opening.drawing {
                ChapterDrawing(path: drawing.path(dark: scheme == .dark), art: art)
            }
            Text(opening.name).font(Typeface.literata(36, relativeTo: .largeTitle).weight(.semibold)).foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            hairline
            if let look = opening.look {
                Text(look).font(Typeface.line).foregroundStyle(Theme.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.ground)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("scene.opening")
    }

    /// The rule, and the accent over it growing from the middle. Only the growth is animated: when the
    /// drawing comes and the page moves down, the accent moves with it at once.
    private var hairline: some View {
        Rectangle().fill(Theme.rule).frame(height: 2)
            .overlay {
                if !reduceMotion {
                    Rectangle().fill(Theme.accent)
                        .animation(.easeOut(duration: 0.25)) { $0.scaleEffect(x: opening.progress, y: 1, anchor: .center) }
                }
            }
    }
}

/// The place's drawing in pencil, in a slot of its full height from the start so nothing moves when it
/// comes; the slot closes only if the drawing cannot be had, leaving the name, hairline and look alone.
private struct ChapterDrawing: View {
    let path: String
    let art: ArtCache?
    @State private var image: CGImage?
    @State private var missing = false

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
            } else {
                Color.clear
            }
        }
        .frame(height: missing ? 0 : 132)
        .accessibilityHidden(true)
        .task(id: path) {
            guard let art else { return missing = true }
            if let fetched = try? await art.image(path, pixels: ArtAhead.drawingPixels) {
                (image, missing) = (fetched, false)
            } else if !Task.isCancelled, image == nil {
                missing = true
            }
        }
    }
}

extension TableViewState {
    /// Opens `line` (a new place's row) on the page, fetches what the place shows, and turns to the
    /// scene once it is in, within the hold. The bass begins on the turned page and plays on over the scene's
    /// picture: the Narrator's words come with the place, so there is no wait for it to fill (decision 64).
    func open(_ line: StoryLine, asks: [ArtAhead.Ask], art: ArtCache?, night: Bool, quietly: Bool) async {
        let id = line.id ?? 0
        opening = Opening(id: id, name: line.text, look: line.look, drawing: line.chapterDrawing)
        sounds?.play(.page)
        sounds?.tune(night ? .night : .day, after: 0.5)
        let clock = ContinuousClock()
        let start = clock.now
        var ready: Duration?
        let fetch = Task { @MainActor in
            if let art {
                await ArtAhead.fetch(asks, art: art) { progress in
                    if self.opening?.id == id { self.opening?.progress = progress }
                }
            }
            ready = clock.now - start
        }
        // Wait in short steps until the hold the arrival time gives has passed, at most the cap.
        while clock.now - start < OpeningHold.hold(ready: ready) {
            try? await Task.sleep(for: .milliseconds(50))
            if Task.isCancelled { break }
        }
        fetch.cancel()
        // A newer place may have opened meanwhile: only this one's page turns here.
        guard opening?.id == id else { return }
        withAnimation(quietly ? nil : .easeOut(duration: 0.3)) { opening = nil }
    }
}
