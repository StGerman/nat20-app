import SwiftUI

/// The table's controls are glass over the story, no tint and no wash under it (design: glass L, Stas
/// 2026-12-05). The regular variant: on a real phone the clear one darkens itself over the light paper
/// into a grey slab (Stas 2026-12-05), as Apple's clear glass is made for photos and video. Where the
/// phone asks for less transparency, glass becomes the solid paper with a hairline (`glass-solid`).
struct TableGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var solid

    func body(content: Content) -> some View {
        if solid {
            content.background(Theme.glassSolid, in: shape).overlay(shape.strokeBorder(Theme.rule))
        } else {
            content.glassEffect(.regular, in: shape)
        }
    }
}

extension View {
    /// Clear glass in `shape`, solid paper under Reduce Transparency.
    public func tableGlass<S: InsettableShape>(in shape: S) -> some View {
        modifier(TableGlass(shape: shape))
    }
}

/// The paper fading out under the top bar, so story lines go faint beneath the clear glass rather than
/// run sharp behind it (Apple's clear glass wants a dimming layer under it).
struct TopFade: View {
    var body: some View {
        LinearGradient(colors: [Theme.ground, Theme.ground.opacity(0.85), Theme.ground.opacity(0)], startPoint: .top, endPoint: .bottom)
            .frame(height: 96)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
