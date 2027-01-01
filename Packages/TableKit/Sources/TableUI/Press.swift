import SwiftUI

/// What a button of the app's own answers a finger with (design §8.1, decision 54): it shrinks a little and
/// its ground goes one step darker, and lifted it comes back on the field's spring. Rows and tabs only darken.
/// When the button acts stays the system's: on lifting, and a finger that slides off sends nothing.
public struct PressStyle<S: Shape>: PrimitiveButtonStyle {
    let shape: S
    let ground: PressGround
    /// Where the ground stands inside the touch area; negative where a row without one darkens past its words.
    let inset: EdgeInsets
    let shrinks: Bool

    public init(in shape: S, on ground: PressGround = .fill, inset: EdgeInsets = EdgeInsets(), shrinks: Bool = true) {
        self.shape = shape
        self.ground = ground
        self.inset = inset
        self.shrinks = shrinks
    }

    public func makeBody(configuration: Configuration) -> some View {
        PressButton(configuration: configuration, style: self)
    }
}

/// The button itself, which counts its taps: a list holds a short one back in case it is a scroll, and then the
/// press comes and goes in one update, where nothing can be drawn of it.
private struct PressButton<S: Shape>: View {
    let configuration: PrimitiveButtonStyleConfiguration
    let style: PressStyle<S>
    @State private var taps = 0

    var body: some View {
        Button(role: configuration.role) {
            taps += 1
            configuration.trigger()
        } label: {
            configuration.label
        }
        .buttonStyle(PressedStyle(style: style, taps: taps))
    }
}

private struct PressedStyle<S: Shape>: ButtonStyle {
    let style: PressStyle<S>
    let taps: Int

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .modifier(Pressing(pressed: configuration.isPressed, taps: taps, style: style))
    }
}

/// What the button stands on, which says what one step darker is.
public enum PressGround {
    /// `fill`, and pressed `fill-2`.
    case fill
    /// The accent, an outline, a picture or nothing at all: a tenth of `ink` over it.
    case other
    /// `ink` itself, which only the page's colour can show on.
    case ink

    /// Laid over the button while it is pressed.
    var step: Color {
        switch self {
        // `fill` and this over it make `fill-2`, in light and in dark.
        case .fill: Theme.fill.opacity(0.8)
        case .other: Theme.ink.opacity(0.1)
        case .ink: Theme.ground.opacity(0.2)
        }
    }
}

extension PrimitiveButtonStyle where Self == PressStyle<RoundedRectangle> {
    /// A row of a list with no ground of its own: it only darkens, a little past its words on both sides.
    public static var pressRow: Self {
        PressStyle(
            in: RoundedRectangle(cornerRadius: 12), on: .other, inset: EdgeInsets(top: 0, leading: -8, bottom: 0, trailing: -8),
            shrinks: false)
    }
}

/// How a press looks, and how long it stands.
enum PressLook {
    /// A button shrinks to this under the finger; a row does not, and nothing does under Reduce Motion.
    static func size(down: Bool, shrinks: Bool, still: Bool) -> Double { down && shrinks && !still ? 0.97 : 1 }

    /// The shortest tap is still seen: a finger lifted after `seen` seconds leaves the button down until 0.1 s
    /// have passed.
    static func wait(after seen: Double) -> Double { max(0, 0.1 - seen) }

    /// A press that came and went inside one frame, as a list sends a short tap's: nothing of it was drawn.
    static func drawn(after seen: Double) -> Bool { seen > 0.008 }

    /// A tap whose press was never seen: the finger is not down, and no press that was drawn ended just now.
    static func missed(held: Bool, sinceLifted: Double?) -> Bool { !held && (sinceLifted ?? 1) > 0.1 }
}

/// The press as it is drawn.
private struct Pressing<S: Shape>: ViewModifier {
    let pressed: Bool
    let taps: Int
    let style: PressStyle<S>
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.isEnabled) private var enabled
    @State private var down = false
    /// A finger is on it, when the last one came, and when the last press that was drawn ended.
    @State private var held = false
    @State private var landed = ContinuousClock.now
    @State private var lifted: ContinuousClock.Instant?

    func body(content: Content) -> some View {
        content
            .overlay {
                style.shape.fill(style.ground.step).padding(style.inset).opacity(down ? 1 : 0)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
            .scaleEffect(PressLook.size(down: down, shrinks: style.shrinks, still: still))
            // As the system's plain style shows a button that can't be pressed now.
            .opacity(enabled ? 1 : 0.5)
            .onChange(of: pressed) { _, pressed in
                held = pressed
                if pressed {
                    landed = .now
                    withAnimation(Self.press) { down = true }
                } else {
                    let seen = landed.duration(to: .now) / .seconds(1)
                    if PressLook.drawn(after: seen) { lifted = .now }
                    letGo(after: PressLook.wait(after: seen))
                }
            }
            .onChange(of: taps) {
                guard PressLook.missed(held: held, sinceLifted: lifted.map { $0.duration(to: .now) / .seconds(1) }) else { return }
                withAnimation(Self.press) {
                    down = true
                } completion: {
                    if !held { letGo(after: PressLook.wait(after: 0.08)) }
                }
            }
    }

    private static var press: Animation { .easeOut(duration: 0.08) }

    private func letGo(after wait: Double) {
        withAnimation(.fieldSpring.delay(wait)) { down = false }
    }
}

/// A button that is glass itself (leave, Settings) takes the system's interactive glass, which answers the
/// finger by its own light. Solid paper under Reduce Transparency has none, so there it darkens.
private struct GlassButton<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var solid

    func body(content: Content) -> some View {
        if solid {
            content.buttonStyle(PressStyle(in: shape, on: .other, shrinks: false)).tableGlass(in: shape)
        } else {
            content.buttonStyle(BareStyle()).glassEffect(.regular.interactive(), in: shape)
        }
    }
}

/// The label alone: the glass around it is what answers, or a tile that answers in its own way.
struct BareStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle())
    }
}

extension View {
    /// A button on glass of its own in `shape`.
    public func glassButton<S: InsettableShape>(in shape: S) -> some View {
        modifier(GlassButton(shape: shape))
    }
}
