import ArtCache
import Screen
import SwiftUI

/// The story's last row, held open for the one whose line comes next (design §7.2, decision 38): the
/// face and the name as the line will have them, "is thinking", and three dots where the words will stand.
struct WaitingRow: View {
    let row: WaitingScreen.Row
    let words: WaitingWords
    let art: ArtCache?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            face.padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(words.name(row)).fontWeight(.semibold).foregroundStyle(Theme.ink2)
                    Text(words.isThinking).italic().foregroundStyle(Theme.ink3)
                }
                .font(.footnote)
                // Another's wait starts its own count.
                ThinkingDots().id(row)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words.spoken(row))
        .accessibilityIdentifier("story.waiting")
        // Read once, as the row opens; the dots run in silence.
        .onChange(of: row, initial: true) { AccessibilityNotification.Announcement(words.spoken(row)).post() }
    }

    @ViewBuilder private var face: some View {
        switch row {
        case .narrator: QuillDisc()
        case .companion(let handle, let name): Portrait(handle: handle, name: name, size: 28, art: art)
        }
    }
}

/// Three dots of ink that light in turn, slower once the wait is long. The words beside them never
/// change: "still thinking" read as a phone that had stuck.
struct ThinkingDots: View {
    @State private var since = Date()
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { time in
            HStack(spacing: 7) {
                ForEach(0..<3, id: \.self) { dot in
                    Circle().fill(Theme.ink2).frame(width: 7, height: 7)
                        .opacity(still ? 1 : Self.light(dot, after: time.date.timeIntervalSince(since)))
                }
            }
            .padding(.leading, 2)
            // A line of narration is 28 high: the words take the dots' place without a jump.
            .frame(height: 28)
        }
    }

    /// How brightly a dot shows: a round is 1.5 s, and 2.6 s after the first 8, each dot lighting a
    /// sixth of a round after the one before it.
    nonisolated static func light(_ dot: Int, after seconds: Double) -> Double {
        let rounds = seconds < 8 ? seconds / 1.5 : 8 / 1.5 + (seconds - 8) / 2.6
        let phase = rounds - Double(dot) / 6
        guard phase > 0 else { return 0.22 }
        let at = phase.truncatingRemainder(dividingBy: 1)
        let lit = max(0, 1 - abs(at - 0.35) / 0.35)
        return 0.22 + 0.78 * lit * lit * (3 - 2 * lit)
    }
}

/// The Narrator where a face would be: he has none, he has a quill.
struct QuillDisc: View {
    var body: some View {
        Mark.feather.image.resizable().frame(width: 16, height: 16).foregroundStyle(Theme.ink2)
            .frame(width: 28, height: 28).background(Theme.fill2, in: Circle())
    }
}

/// The narration as it is written: pale until it is told, the quill at the end of its last line.
struct PreviewText: View {
    let text: String

    var body: some View {
        Text(text).font(Typeface.narration).lineSpacing(Typeface.narrationSpacing).foregroundStyle(Theme.ink3)
            .fixedSize(horizontal: false, vertical: true)
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                GeometryReader { space in
                    if let written = layouts.last, let line = written.layout.last {
                        let (origin, end) = (space[written.origin], line.typographicBounds.rect)
                        // After a full line the quill stands in the page's margin, never on the words.
                        Quill().position(x: min(origin.x + end.maxX + 14, space.size.width + 12), y: origin.y + end.midY)
                    }
                }
            }
    }
}

private struct Quill: View {
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let mark = Mark.feather.image.resizable().frame(width: 20, height: 20).foregroundStyle(Theme.ink2)
        if still {
            mark
        } else {
            mark.phaseAnimator([false, true]) { quill, up in
                quill.rotationEffect(.degrees(up ? -8 : 0)).offset(x: up ? 3 : 0, y: up ? -2 : 0)
            } animation: { _ in
                .easeInOut(duration: 0.8)
            }
        }
    }
}

/// The table in the dock while nobody asks the player (design §7.1): the Narrator's quill and every
/// companion, always in the same places, a ring breathing around each one who is thinking now.
struct PartyRow: View {
    let waiting: WaitingScreen
    let line: String
    let art: ArtCache?

    var body: some View {
        HStack(spacing: 12) {
            QuillDisc().modifier(ThinkingRing(on: waiting.narrator))
            ForEach(waiting.companions, id: \.handle) { companion in
                Portrait(handle: companion.handle, name: companion.name, size: 28, art: art).modifier(ThinkingRing(on: companion.thinking))
            }
            Text(line).font(.subheadline).foregroundStyle(Theme.ink3).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 4)
        .frame(minHeight: 44)
    }
}

/// A ring around someone who is thinking; the others stand back.
private struct ThinkingRing: ViewModifier {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        content.opacity(on ? 1 : 0.45)
            .overlay { if on { ring.padding(-4).transition(.opacity) } }
            .animation(.easeOut(duration: 0.2), value: on)
    }

    @ViewBuilder private var ring: some View {
        let circle = Circle().strokeBorder(Theme.ink2, lineWidth: 1.5)
        if still {
            circle
        } else {
            circle.phaseAnimator([false, true]) { ring, out in
                ring.opacity(out ? 1 : 0.25).scaleEffect(out ? 1.08 : 1)
            } animation: { _ in
                .easeInOut(duration: 1.2)
            }
        }
    }
}
