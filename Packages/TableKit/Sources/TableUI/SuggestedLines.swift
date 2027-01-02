import SwiftUI

/// Three moves suggested for the hero (design §7.1, decision 49). A tap puts a line in the field and never
/// sends it. While the lines are late, bars hold their places, and the words come up where the bars stood
/// (decision 53); lines that are ready when the dock opens are simply there.
struct SuggestedLines: View {
    /// Nil while the table is still writing them.
    let rows: [String]?
    /// The line's words, and its place from 1.
    let take: (String, Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(0..<(rows?.count ?? 3), id: \.self) { place in
                SuggestedLine(text: rows?[place], place: place) { take($0, place + 1) }
            }
        }
        // A line of two rows keeps both when the field under it grows.
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension AnyTransition {
    /// The rows close upward as the dock does, and never cross what stands under them.
    static var closing: AnyTransition {
        .modifier(active: Closing(shown: 0), identity: Closing(shown: 1))
    }
}

private struct Closing: ViewModifier {
    /// How much of the height is left, from the top.
    let shown: Double

    func body(content: Content) -> some View {
        content.clipShape(Rectangle().scale(x: 1, y: shown, anchor: .top)).opacity(shown)
    }
}

private struct SuggestedLine: View {
    let text: String?
    /// From 0.
    let place: Int
    let take: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var still

    private var fade: Animation { .easeOut(duration: 0.24).delay(still ? 0 : Double(place) * 0.07) }

    var body: some View {
        Button {
            if let text { take(text) }
        } label: {
            // Both stand in the row all the while and only fade, so that neither stays behind when the row moves.
            ZStack(alignment: .leading) {
                WaitingBar(part: [0.74, 0.86, 0.62][place % 3], late: Double(place) * 0.11)
                    .animation(fade) { $0.opacity(text == nil ? 1 : 0) }
                Text(text ?? "").font(.body.weight(.semibold)).multilineTextAlignment(.leading).foregroundStyle(Theme.ink)
                    .padding(.vertical, 10)
                    .animation(fade) { $0.opacity(text == nil ? 0 : 1) }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: 18))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(in: RoundedRectangle(cornerRadius: 18)))
        // Not `disabled`, which would dim the row: the bars stand on the lines' own ground.
        .allowsHitTesting(text != nil)
        .accessibilityHidden(text == nil)
        // A name of its own while it is a bar: the UI tests find a hidden view by it, a reader does not.
        .accessibilityIdentifier("dock.\(text == nil ? "bar" : "suggested").\(place + 1)")
    }
}

/// A grey bar where words will stand. A glare crosses it three times and then it stands still: motion beside
/// text that is being read ends within five seconds (WCAG 2.2.2). With Reduce Motion there is none.
private struct WaitingBar: View {
    /// Its share of the row's width.
    let part: Double
    /// Seconds after the row above.
    let late: Double
    @State private var crossed = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { row in
            let width = row.size.width * part
            Capsule().fill(Theme.fill2)
                .overlay(alignment: .leading) {
                    LinearGradient(colors: [.clear, Theme.ink.opacity(0.14), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: width * 0.6)
                        .offset(x: crossed ? width : -width * 0.6)
                }
                .frame(width: width, height: 12)
                .clipShape(Capsule())
                .frame(maxHeight: .infinity)
        }
        .frame(height: 12)
        .onAppear {
            guard !still else { return }
            withAnimation(.easeInOut(duration: 1.5).repeatCount(3, autoreverses: false).delay(late)) { crossed = true }
        }
    }
}
