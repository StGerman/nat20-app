import SwiftUI

/// The book's title page (Table link T2, Stas 2026-12-05): the chapter page's centred block where the
/// chapter's stands — the company's quill with its drop of ink, "Fine Print", the hairline, the told
/// line — and what the page offers at its foot. The hairline rests plain; while the phone is busy
/// (starting, reaching the table) the accent draws along it from the middle. Reduce Motion: it rests.
public struct TitlePage<Foot: View>: View {
    let name: String
    let line: String
    let busy: Bool
    let foot: Foot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    public init(name: String, line: String, busy: Bool = false, @ViewBuilder foot: () -> Foot) {
        (self.name, self.line, self.busy, self.foot) = (name, line, busy, foot())
    }

    public var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 20) {
                Image("quill", bundle: .module).resizable().scaledToFit().frame(height: 112).accessibilityHidden(true)
                Text(name).font(Typeface.title).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                hairline
                Text(line).font(Typeface.line).foregroundStyle(Theme.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("link.line")
            }
            .padding(.horizontal, 32)
            .padding(.top, 118)
            Spacer(minLength: 24)
            foot
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.ground.ignoresSafeArea())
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
