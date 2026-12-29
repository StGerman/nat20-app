import ArtCache
import SwiftUI

/// The hero as the dock shows them beside an empty field, and the way to their sheet (decision 50).
struct DockHero {
    let handle: String
    let name: String
    /// What VoiceOver says a tap does.
    let hint: String
    let art: ArtCache?
    let open: () -> Void
}

/// The hero's portrait beside the field, and how it gives way to words (decision 52): the field's right
/// edge travels into its place and pushes it off past the dock's edge. The words themselves never wait.
struct HeroBeside: ViewModifier {
    /// Nil where nobody stands beside this view.
    let hero: DockHero?
    /// There are words: the hero is off.
    let gone: Bool
    /// The portrait is its own circle of glass, beside the glass that is the field.
    var glass = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.animationSpeed) private var speed

    /// Nil where nothing moves: the portrait fades where it stands.
    private var spring: Animation? { reduceMotion ? nil : speed.fieldSpring }

    func body(content: Content) -> some View {
        content
            .padding(.trailing, hero == nil || gone ? 0 : size + 10)
            .overlay(alignment: .bottomTrailing) {
                if let hero {
                    portrait(hero)
                        .modifier(Leaving(gone: gone ? 1 : 0, way: spring == nil ? 0 : size + 12))
                        .animation(spring ?? .fieldFade, value: gone)
                }
            }
            .animation(spring, value: gone)
    }

    private var size: CGFloat { glass ? 48 : 40 }

    @ViewBuilder private func portrait(_ hero: DockHero) -> some View {
        let button = Button(action: hero.open) {
            Portrait(handle: hero.handle, name: hero.name, size: 40, art: hero.art)
                .frame(width: max(size, 44), height: max(size, 44)).contentShape(Rectangle())
        }
        .accessibilityLabel(hero.name)
        .accessibilityHint(hero.hint)
        // No name either while they are off: the UI tests find a hidden view by it, a reader does not.
        .accessibilityIdentifier(gone ? "" : "dock.portrait")
        .accessibilityHidden(gone)
        .allowsHitTesting(!gone)
        if glass {
            button.glassButton(in: Circle())
        } else {
            // A finger's 44 around a circle of 40, whose edge stands on the lines' edge.
            button.buttonStyle(PressStyle(in: Circle().inset(by: 2), on: .other)).padding(.trailing, -2)
        }
    }
}

/// On the way off: moved and never faded, and not drawn once it is past the edge. With no way to go
/// (Reduce Motion) it fades where it stands.
private struct Leaving: ViewModifier, Animatable {
    var gone: CGFloat
    let way: CGFloat

    nonisolated var animatableData: CGFloat {
        get { gone }
        set { gone = newValue }
    }

    func body(content: Content) -> some View {
        content.offset(x: gone * way).opacity(way == 0 ? 1 - gone : gone < 0.99 ? 1 : 0)
    }
}

extension Animation {
    /// The field, the portrait and the arrow move on one spring, as Telegram's field does (decision 52).
    static let fieldSpring = Animation.spring(response: 0.33, dampingFraction: 0.9)
    static let fieldFade = Animation.easeOut(duration: 0.2)
}
