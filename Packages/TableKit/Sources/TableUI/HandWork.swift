import Screen
import Seat
import SwiftUI

/// The ink hand at work (design §8.1, decision 58): the words are written from the left, and a strike
/// runs along them, one line after another as a pen goes.
struct HandRenderer: TextRenderer {
    /// How much of the words is written, and how much of the strike is drawn, from 0 to 1.
    var written = 1.0
    var struck = 0.0
    var strike = Theme.ink2

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(written, struck) }
        set { (written, struck) = (newValue.first, newValue.second) }
    }

    /// The hand leans out of its box.
    var displayPadding: EdgeInsets { EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let lines = layout.map(\.typographicBounds)
        let widths = lines.map { Double($0.width) }
        let (words, crossed) = (Self.reach(written, along: widths), Self.reach(struck, along: widths))
        for (place, line) in layout.enumerated() {
            let bounds = lines[place]
            var paper = context
            if written < 1 {
                // The hand leans out of its box, so the box is taken wider than the words.
                guard words[place] > 0 else { continue }
                let box = bounds.rect.insetBy(dx: -8, dy: -8)
                let done = box.width * words[place] / widths[place]
                paper.clip(to: Path(CGRect(x: box.minX, y: box.minY, width: done, height: box.height)))
            }
            paper.draw(line)
            guard crossed[place] > 0 else { continue }
            // Where Caveat has its own strike: a quarter of its ascent over the line it stands on.
            let height = bounds.origin.y - bounds.ascent / 4
            var stroke = Path()
            stroke.move(to: CGPoint(x: bounds.origin.x, y: height))
            stroke.addLine(to: CGPoint(x: bounds.origin.x + crossed[place], y: height))
            context.stroke(stroke, with: .color(strike), style: StrokeStyle(lineWidth: bounds.ascent / 18, lineCap: .round))
        }
    }

    /// How far along each line the pen has come, when `part` of all the lines together is done.
    static func reach(_ part: Double, along widths: [Double]) -> [Double] {
        var left = widths.reduce(0, +) * min(max(part, 0), 1)
        return widths.map { width in
            defer { left = max(0, left - width) }
            return min(width, left)
        }
    }
}

/// One of the clerk's "but"s. At the reading each one still standing strikes when touched, and once the
/// table returns it struck, the pen crosses it. One struck before the page opened is simply crossed.
struct ObservationRow: View {
    let line: BookScreen.Line
    /// The question is open.
    let open: Bool
    let words: BookWords
    let send: (Wire.PlayerIntent) -> Void
    @State private var struck: Double
    @Environment(\.animationSpeed) private var speed
    @Environment(\.accessibilityReduceMotion) private var still

    init(line: BookScreen.Line, open: Bool, words: BookWords, send: @escaping (Wire.PlayerIntent) -> Void) {
        (self.line, self.open, self.words, self.send) = (line, open, words, send)
        _struck = State(initialValue: line.struck ? 1 : 0)
    }

    var body: some View {
        // One view around both, so the pen's place outlives the button it was asked for on.
        VStack(alignment: .leading, spacing: 0) {
            if let number = line.strike, open {
                Button {
                    send(.option(.init(number: number)))
                } label: {
                    HStack(spacing: 8) {
                        text
                        Text(words.strike).font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                    }
                    .frame(minHeight: 44)
                    .overlay(alignment: .bottom) { Rectangle().fill(Theme.rule).frame(height: 1) }
                }
                .buttonStyle(.pressRow)
                .accessibilityLabel("\(words.strike): \(line.text)")
            } else {
                text
            }
        }
        .onChange(of: line.struck) { _, now in
            withAnimation(speed.motion(0.55, still: still)) { struck = now ? 1 : 0 }
        }
    }

    /// The screen reader is told of the strike too.
    private var text: some View { ClerksLine(text: line.text, struck: struck).accessibilityValue(struck > 0 ? words.struck : "") }
}

/// One of the clerk's lines: the small hand in the second ink.
struct ClerksLine: View {
    let text: String
    var struck = 0.0

    var body: some View {
        Text(text).font(Typeface.hand(19).weight(.medium)).foregroundStyle(Theme.ink2)
            .textRenderer(HandRenderer(struck: struck))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The clerk's wait: his quill makes short strokes, slower once the wait is long, as the three dots are.
struct WritingFeather: View {
    @State private var since = Date()
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { time in
            let at = still ? Stroke() : Self.stroke(after: time.date.timeIntervalSince(since))
            Mark.feather.image.resizable().frame(width: 16, height: 16).foregroundStyle(Theme.ink2)
                .rotationEffect(.degrees(at.turn)).offset(x: at.across, y: at.down)
        }
        .padding(.trailing, 6)
        .accessibilityHidden(true)
    }

    struct Stroke: Equatable {
        var across = 0.0
        var down = 0.0
        var turn = 0.0
    }

    /// Where the quill is: a stroke is 0.7 s, and 1.2 s after the first 8.
    nonisolated static func stroke(after seconds: Double) -> Stroke {
        let strokes = seconds < 8 ? max(0, seconds) / 0.7 : 8 / 0.7 + (seconds - 8) / 1.2
        let at = strokes.truncatingRemainder(dividingBy: 1)
        let stops: [(at: Double, stroke: Stroke)] = [
            (0, Stroke()), (0.3, Stroke(across: 3, down: 1, turn: -7)), (0.65, Stroke(across: 6, down: -1, turn: 4)), (1, Stroke()),
        ]
        let next = stops.firstIndex { $0.at > at } ?? stops.count - 1
        let (from, to) = (stops[next - 1], stops[next])
        let part = (at - from.at) / (to.at - from.at)
        let eased = part * part * (3 - 2 * part)
        func between(_ one: Double, _ other: Double) -> Double { one + (other - one) * eased }
        return Stroke(
            across: between(from.stroke.across, to.stroke.across), down: between(from.stroke.down, to.stroke.down),
            turn: between(from.stroke.turn, to.stroke.turn))
    }
}

/// The hero's name written at the foot of the page once the table has closed the book. It stands for a
/// moment to be read, and then the title page takes the screen.
struct Signature: View {
    let name: String
    /// The pen begins, and is done in so many seconds.
    let signs: (Double) -> Void
    /// The name's last stroke is done.
    let signed: () -> Void
    let read: () -> Void
    @State private var written = 0.0
    @Environment(\.animationSpeed) private var speed
    @Environment(\.momentsHold) private var holds
    @Environment(\.accessibilityReduceMotion) private var still

    /// How long the finished name stands: time to read it, which no speed changes.
    private static let stands = Duration.seconds(0.8)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(Typeface.hand(38).weight(.semibold)).foregroundStyle(Theme.ink)
                .textRenderer(HandRenderer(written: written))
                .fixedSize(horizontal: false, vertical: true).padding(.leading, 8)
            Rectangle().fill(Theme.ink3).frame(height: 1.5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Theme.ground.ignoresSafeArea())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("book.signature")
        .task {
            let time = still ? nil : speed.time(0.85)
            signs(time ?? 0)
            if let time {
                withAnimation(.timingCurve(0.45, 0.1, 0.5, 1, duration: time)) { written = 1 }
                try? await Task.sleep(for: .seconds(time))
            } else {
                written = 1
            }
            guard !Task.isCancelled else { return }
            signed()
            if holds { return }
            try? await Task.sleep(for: Self.stands)
            if !Task.isCancelled { withAnimation(speed.motion(0.35, still: still)) { read() } }
        }
    }
}
