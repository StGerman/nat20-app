import ArtCache
import Screen
import SwiftUI

extension EnvironmentValues {
    /// Moves on with every event the screen applies: a picture the table refused (it had not named it
    /// yet) is asked for again then, after ArtCache's short hold, so it comes once the table names it.
    @Entry var artAsk = 0
}

/// What a situation names that the screen is about to draw: the place's picture, its plan and the faces
/// present, with the sizes the views ask for them, so they are in hand before their rows show.
enum ArtAhead {
    /// One picture: the first of `paths` the table serves (a face falls back as `Portrait` does).
    struct Ask: Hashable {
        let paths: [String]
        let pixels: Int
        init(path: String, pixels: Int) { (paths, self.pixels) = ([path], pixels) }
        init(paths: [String], pixels: Int) { (self.paths, self.pixels) = (paths, pixels) }
    }

    static let openerPixels = 1_600
    static let planPixels = 2_400
    /// The chapter page's drawing, up to 132 points high, three device pixels a point.
    static let drawingPixels = 600
    /// One face size is enough ahead: ArtCache's URLCache keeps the bytes, other sizes only decode.
    static let facePixels = 132
    /// How many pictures are asked for at once.
    static let inFlight = 4

    static func asks(_ screen: Screen) -> [Ask] {
        let event = screen.view.situation?.body
        var asks: [Ask] = []
        // The chapter page's drawing first, both themes: two small files, so the page has it at once and
        // a change of scheme there too.
        if let drawing = screen.view.story.last(where: { $0.beat == .plate })?.chapterDrawing {
            asks += [drawing.light, drawing.dark].map { Ask(path: $0, pixels: drawingPixels) }
        }
        if let picture = event?["place"]?["picture"]?["art"]?.string { asks.append(Ask(path: picture, pixels: openerPixels)) }
        for case .string(let plan) in (event?["place"]?["plan_art"]?.object ?? [:]).values {
            asks.append(Ask(path: plan, pixels: planPixels))
        }
        let situation = event?["situation"]
        let present = [situation?["me"]].compactMap(\.self) + (situation?["creatures"]?.array ?? [])
        for creature in present {
            guard let handle = creature["handle"]?.string else { continue }
            asks.append(Ask(paths: Portrait.paths(handle, kind: creature["kind"]?.string), pixels: facePixels))
        }
        return asks
    }

    /// Fetches every ask, a few at a time; reports how many came, for the opening's hairline.
    static func fetch(_ asks: [Ask], art: ArtCache, progress: @escaping @MainActor (Double) -> Void) async {
        guard !asks.isEmpty else { return await progress(1) }
        var done = 0
        await withTaskGroup(of: Void.self) { group in
            var waiting = asks[...]
            func next() {
                guard let ask = waiting.popFirst() else { return }
                group.addTask {
                    for path in ask.paths where !Task.isCancelled {
                        if (try? await art.image(path, pixels: ask.pixels)) != nil { return }
                    }
                }
            }
            for _ in 0..<inFlight { next() }
            for await _ in group {
                done += 1
                await progress(Double(done) / Double(asks.count))
                if Task.isCancelled { group.cancelAll() } else { next() }
            }
        }
    }
}
