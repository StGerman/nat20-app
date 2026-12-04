import SwiftUI

/// The sixteen Lucide marks of the design system (decision 0098), drawn in the text's colour and never
/// without their word.
public enum Mark: String, CaseIterable, Sendable {
    case bookOpen = "book-open"
    case map
    case landPlot = "land-plot"
    case mapPin = "map-pin"
    case users
    case scrollText = "scroll-text"
    case coins, footprints, tent, sunrise, moon, swords, shield
    case heartPulse = "heart-pulse"
    case flaskRound = "flask-round"
    case lock

    public var image: Image {
        // Never without its word, so the word is what VoiceOver reads.
        Image(decorative: "Marks/\(rawValue)", bundle: .module).renderingMode(.template)
    }
}

/// A mark over its word, as the bottom bar shows them.
struct MarkOverWord: View {
    let mark: Mark
    let word: String

    var body: some View {
        VStack(spacing: 2) {
            mark.image.resizable().frame(width: 22, height: 22)
            Text(word).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}
