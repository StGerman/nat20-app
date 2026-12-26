import CoreText
import SwiftUI

/// The Fine Print tokens (design system «Fine Print»): one asset catalog with a light and a dark value
/// for each, so every view follows the phone's appearance or the one picked in Settings.
public enum Theme {
    public static let ground = color("ground")
    public static let ink = color("ink")
    public static let ink2 = color("ink-2")
    public static let ink3 = color("ink-3")
    public static let accent = color("accent")
    public static let onAccent = color("on-accent")
    public static let heal = color("heal")
    public static let harm = color("harm")
    public static let line = color("line")
    public static let rule = color("rule")
    public static let fill = color("fill")
    public static let fill2 = color("fill-2")
    public static let glassSolid = color("glass-solid")
    public static let dim = color("dim")
    public static let shadow = color("shadow")
    /// The party's map only: the Dead Man's pencil and the company's ink (design system, the party's map).
    public static let pencil = color("pencil")
    public static let mapInk = color("map-ink")

    private static func color(_ name: String) -> Color {
        Color(name, bundle: .module)
    }
}

/// The three voices (decision 0098): Literata for everything the Narrator says, the system font for
/// everything the table says, and the engine's fine print in Literata small. Every size follows
/// Dynamic Type through `relativeTo`.
public enum Typeface {
    /// Narration and speech: 18 on 28 (design §7.2).
    public static let narration = literata(18, relativeTo: .body)
    public static let place = literata(27, relativeTo: .largeTitle).weight(.medium)
    /// A block's title inside the story: "Against you" (design §7.2, decision 42).
    public static let heading = literata(22, relativeTo: .title2).weight(.semibold)
    public static let finePrint = literata(12.5, relativeTo: .caption)
    public static let title = literata(40, relativeTo: .largeTitle).weight(.semibold)
    public static let titleSmall = literata(34, relativeTo: .largeTitle).weight(.semibold)
    public static let line = literata(17, relativeTo: .body).italic()
    /// Added to Literata's own leading, so 18 points sit on about 28.
    public static let narrationSpacing: CGFloat = 4

    /// The ink hand (Caveat), what is written in the arrivals book (CON-88; the map's ink, design guide).
    public static func hand(_ size: CGFloat) -> Font {
        Fonts.register()
        return .custom("Caveat", size: size, relativeTo: .title3)
    }

    public static func literata(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        Fonts.register()
        return .custom("Literata", size: size, relativeTo: style)
    }
}

#if os(macOS)
    extension Typeface {
        /// Literata at its bold weight for drawing into a picture, where there is no SwiftUI text.
        public static func literataBold(_ size: CGFloat) -> CTFont {
            Fonts.register()
            let weight = 0x7767_6874  // 'wght', the variable file's axis
            let bold = CTFontDescriptorCreateWithAttributes(
                [kCTFontNameAttribute: "Literata", kCTFontVariationAttribute: [weight: 700]] as CFDictionary)
            return CTFontCreateWithFontDescriptor(bold, size, nil)
        }
    }
#endif

/// Literata's two variable files and Caveat's, bundled with their licences (`Resources/Fonts/OFL.txt`,
/// `Resources/Fonts/Caveat-OFL.txt`).
enum Fonts {
    /// Registers the files once for this process; a second call does nothing.
    static func register() {
        _ = registered
    }

    private static let registered: Bool = {
        let urls = ["Literata", "Literata-Italic", "Caveat"].compactMap {
            Bundle.module.url(forResource: $0, withExtension: "ttf", subdirectory: "Fonts")
        }
        CTFontManagerRegisterFontURLs(urls as CFArray, .process, true, nil)
        return true
    }()
}

/// The licence texts the app shows in Credits (spec §5.4): Literata's and Caveat's OFL and the marks' ISC.
public enum Licences {
    public static var literata: String { text("OFL", "txt", in: "Fonts") }
    public static var caveat: String { text("Caveat-OFL", "txt", in: "Fonts") }
    public static var marks: String { text("Marks-LICENSE", "txt", in: nil) }

    private static func text(_ name: String, _ ext: String, in folder: String?) -> String {
        guard let url = Bundle.module.url(forResource: name, withExtension: ext, subdirectory: folder) else { return "" }
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }
}
