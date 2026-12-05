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
    var progress: Double = 0
}

/// "The page turns": the place takes the whole story page for a beat, the name large, a hairline under
/// it that the accent draws along as the pictures arrive, the look line under that; then the scene. An
/// empty slot above the name waits for an ornament (none chosen yet). Reduce Motion: no drawing.
struct SceneOpeningPage: View {
    let opening: Opening
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer()
            Color.clear.frame(height: 56).accessibilityHidden(true)
            Text(opening.name).font(Typeface.literata(36, relativeTo: .largeTitle).weight(.semibold)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            GeometryReader { space in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Theme.rule)
                    if !reduceMotion {
                        Rectangle().fill(Theme.accent).frame(width: space.size.width * opening.progress)
                            .animation(.easeOut(duration: 0.25), value: opening.progress)
                    }
                }
            }
            .frame(height: 1.5)
            if let look = opening.look {
                Text(look).font(Typeface.line).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Theme.ground)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("scene.opening")
    }
}

extension TableViewState {
    /// Opens `line` (a new place's row) on the page, fetches what the place shows, and turns to the
    /// scene once it is in, within the hold.
    func open(_ line: StoryLine, asks: [ArtAhead.Ask], art: ArtCache?, quietly: Bool) async {
        let id = line.id ?? 0
        opening = Opening(id: id, name: line.text, look: line.look)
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
