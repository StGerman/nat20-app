import SwiftUI

/// A row's words as the pen writes them (decision 46): the paragraph has its whole room from the start,
/// and each word comes up out of the paper at its time. With no ink the text stands as it is.
struct InkText: View {
    let text: String
    let ink: Ink?

    var body: some View {
        if let ink {
            let _ = Probe.hit("inkText")
            let words = Self.marked(ink)
            TimelineView(InkSchedule(until: ink.dry)) { time in
                let _ = Probe.hit("tick", late: Date.now.timeIntervalSince(time.date))
                words.textRenderer(InkRenderer(ink: ink, now: time.date))
            }
            // One text, whole from the start, whatever the pen has come to.
            .accessibilityRepresentation { Text(text) }
            .transition(.identity)
        } else {
            Text(text).transition(.identity)
        }
    }

    /// The text with every word marked by its place, so the renderer can tell one from the next.
    private static func marked(_ ink: Ink) -> Text {
        var parts = LocalizedStringKey.StringInterpolation(literalCapacity: 0, interpolationCount: ink.words.count)
        for (place, word) in ink.words.enumerated() {
            parts.appendInterpolation(Text(verbatim: word).customAttribute(WordMark(place: place)))
        }
        return Text(LocalizedStringKey(stringInterpolation: parts))
    }
}

/// A line of Settings, written out at the speed chosen there and again at every change.
public struct SpeedSample: View {
    let text: String
    let speed: TextSpeed
    @State private var ink: Ink?

    public init(text: String, speed: TextSpeed) { (self.text, self.speed) = (text, speed) }

    public var body: some View {
        InkText(text: text, ink: ink)
            .font(Typeface.narration)
            .onChange(of: speed, initial: true) {
                var ink = Ink(text, at: speed)
                ink.write(.now)
                self.ink = ink
            }
    }
}

private struct WordMark: TextAttribute {
    let place: Int
}

private struct InkRenderer: TextRenderer {
    let ink: Ink
    let now: Date

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let began = Date.now
        defer {
            let took = Date.now.timeIntervalSince(began)
            Task { @MainActor in Probe.hit("draw", spent: took) }
        }
        for line in layout {
            for run in line {
                let light = run[WordMark.self].map { ink.light($0.place, at: now) } ?? 1
                guard light > 0 else { continue }
                var paper = context
                paper.opacity = light
                paper.draw(run)
            }
        }
    }
}

/// Sixty times a second until the last word shows in full, and never again: a page of written rows
/// draws nothing.
struct InkSchedule: TimelineSchedule {
    let until: Date

    func entries(from start: Date, mode: TimelineScheduleMode) -> AnySequence<Date> {
        AnySequence(sequence(first: start) { $0 >= until ? nil : min($0 + 1 / 60, until) })
    }
}
