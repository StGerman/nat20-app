import ArtCache
import Screen
import SwiftUI

/// One sheet of the map, filling the whole page edge to edge under the bars' glass: a pinch zooms in
/// up to three times (and out no further than the page), a drag pans, a double tap brings it back; it
/// opens on the party's mark, or on the note «Показать» opened it at.
struct MapLayer: View {
    let map: PartyMap
    let sheet: PartyMap.Sheet
    /// Pieces that fade in once, in 600 ms (Reduce Motion: they appear).
    let showing: [String]
    /// "We are here.", the mark's VoiceOver line.
    let here: String
    let art: ArtCache?
    @Environment(\.displayScale) private var displayScale
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        GeometryReader { space in
            let fit = max(space.size.height / sheet.height, space.size.width / sheet.width)
            let whole = fit
            let most = max(fit * 3, 2 / displayScale)
            let scale = min(max(fit * zoom * pinch, whole), most)
            ScrollView([.horizontal, .vertical]) {
                SheetDrawing(map: map, sheet: sheet, scale: scale, showing: showing, here: here, art: art)
                    .frame(width: sheet.width * scale, height: sheet.height * scale)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(UnitPoint(x: focus.x / sheet.width, y: focus.y / sheet.height))
            .gesture(
                MagnifyGesture().updating($pinch) { value, gesture, _ in gesture = value.magnification }
                    .onEnded { zoom = min(max(zoom * $0.magnification, whole / fit), most / fit) }
            )
            .onTapGesture(count: 2) { withAnimation(.easeOut(duration: 0.25)) { zoom = 1 } }
        }
        .ignoresSafeArea()
        .accessibilityIdentifier("map")
    }

    /// The note being shown, else the party's mark, else the sheet's middle.
    private var focus: CGPoint {
        if let piece = sheet.pieces.first(where: { showing.contains($0.id) }) {
            return CGPoint(x: piece.x + piece.width / 2, y: piece.y + piece.height / 2)
        }
        if let mark = sheet.mark, mark.count == 2 { return CGPoint(x: mark[0], y: mark[1]) }
        return CGPoint(x: sheet.width / 2, y: sheet.height / 2)
    }
}

/// The base, then each piece at its place, then the mark in the accent.
struct SheetDrawing: View {
    let map: PartyMap
    let sheet: PartyMap.Sheet
    let scale: CGFloat
    let showing: [String]
    let here: String
    let art: ArtCache?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        ZStack(alignment: .topLeading) {
            ArtImage(path: dark ? sheet.dark : sheet.light, pixels: Int(max(sheet.width, sheet.height)), art: art)
                .frame(width: sheet.width * scale, height: sheet.height * scale)
            ForEach(sheet.pieces, id: \.id) { piece in
                PieceImage(path: map.art(piece, dark: dark), fresh: showing.contains(piece.id), art: art)
                    .frame(width: piece.width * scale, height: piece.height * scale)
                    .offset(x: piece.x * scale, y: piece.y * scale)
                    .accessibilityElement()
                    .accessibilityLabel(piece.label ?? "")
                    .accessibilityAddTraits(.isImage)
                    .accessibilityHidden(piece.label == nil)
            }
            if let mark = sheet.mark, mark.count == 2 {
                Circle().fill(Theme.accent).overlay(Circle().strokeBorder(Theme.onAccent, lineWidth: 2))
                    .frame(width: 18, height: 18)
                    .offset(x: mark[0] * scale - 9, y: mark[1] * scale - 9)
                    .accessibilityLabel(here)
            }
        }
    }
}

/// A picture from the table's art, empty until it comes; `loaded` runs once it is there.
struct ArtImage: View {
    let path: String
    let pixels: Int
    let art: ArtCache?
    var loaded: () -> Void = {}
    @State private var image: CGImage?
    @State private var shown: String?
    @Environment(\.artAsk) private var ask

    var body: some View {
        Group {
            if let image { Image(decorative: image, scale: 1).resizable() } else { Color.clear }
        }
        .task(id: "\(path)#\(ask)") {
            if shown != path { (image, shown) = (nil, nil) }
            guard image == nil, let art else { return }
            guard let fetched = try? await art.image(path, pixels: pixels), !Task.isCancelled else { return }
            (image, shown) = (fetched, path)
            loaded()
        }
    }
}

/// A baked piece; a fresh one fades in once its picture is there (Reduce Motion: it appears).
struct PieceImage: View {
    let path: String
    let fresh: Bool
    let art: ArtCache?
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ArtImage(path: path, pixels: 1_024, art: art) {
            guard fresh else { return }
            if reduceMotion { shown = true } else { withAnimation(.easeIn(duration: 0.6)) { shown = true } }
        }
        .opacity(fresh && !shown ? 0 : 1)
    }
}
