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

/// Glass shapes inside, closer than a drop's neck, run together as one.
struct OneGlass: ViewModifier {
    nonisolated static let spacing: CGFloat = 28

    func body(content: Content) -> some View {
        GlassEffectContainer(spacing: Self.spacing) { content }
    }
}

extension View {
    /// Regular glass in `shape`, solid paper under Reduce Transparency.
    public func tableGlass<S: InsettableShape>(in shape: S) -> some View {
        modifier(TableGlass(shape: shape))
    }
}
