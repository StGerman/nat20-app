import Foundation

/// The Narrator's pen (design §8.2, decision 67): one short stroke for each word he writes, off until the player
/// turns it on. Its volume is the bass's.
extension Sounds {
    /// The pen is heard.
    public nonisolated static let pen = "sound.pen"

    func stroke() {
        if saved.bool(forKey: Self.pen), !out.othersPlay { scratch() }
    }

    /// The pen as it is turned on in Settings: four words.
    public func samplePen() async {
        for _ in 0..<4 {
            scratch()
            try? await Task.sleep(for: .milliseconds(170))
            if Task.isCancelled { return }
        }
    }

    private func scratch() {
        let volume = volume(Self.music)
        guard volume > 0, let (take, count) = next("pen") else { return }
        var playing = Playing(take: take)
        vary(&playing, count, volume)
        out.stroke(playing)
    }
}

extension TableViewState {
    /// Scratches the words the Narrator is writing, each as it begins to show, until they are done or change.
    func scratch(clock: () -> Date = { .now }) async {
        for start in strokes(after: clock()) {
            try? await Task.sleep(for: .seconds(max(0, start.timeIntervalSince(clock()))))
            if Task.isCancelled { return }
            stroked = start
            sounds?.stroke()
        }
    }

    /// When the words still to come begin. None while nobody writes or somebody else speaks, and none for a dash.
    func strokes(after now: Date) -> [Date] {
        guard pen.until != nil, let row = pen.last, let ink = pen.inks[row], story.last(where: { $0.id == row })?.narrated == true
        else { return [] }
        let from = max(stroked, now - 0.05)
        return zip(ink.words, ink.starts).filter { word, start in
            start > from && word.contains { $0.isLetter || $0.isNumber }
        }.map(\.1)
    }
}
