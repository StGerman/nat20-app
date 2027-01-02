import ArtCache
import Screen
import SwiftUI

/// «Где все» (design §7.3, spec P2): the table's layout of the place, drawn from the yard the screen
/// placed, with a face for everyone and "you" on the player; on the road, the road's lines and a way
/// to the map. A place that has a model is shown as one (docs/who-is-where-design.md), and its painted plan
/// stands until the model is ready, or for good when it does not open.
struct WherePage: View {
    let screen: Screen
    let art: ArtCache?
    let place: PlaceModel
    /// Where the top bar ends and the dock begins, in the window.
    var bars: (top: CGFloat, dock: CGFloat) = (0, 0)
    let openMap: () -> Void

    var body: some View {
        switch screen.lens {
        case .yard(let yard):
            let (language, diorama) = (screen.chrome.language, screen.view.diorama())
            let away = yard.away ?? []
            // The strips take their room under the top bar, so nobody and no name on the map lies under them.
            let bars = (top: self.bars.top + CGFloat(away.count) * AwayStrips.room, dock: self.bars.dock)
            ZStack {
                if let diorama, let model = diorama.model, let painter = place.painter(for: model) {
                    PlacePage(yard: yard, diorama: diorama, painter: painter, place: place, language: language, art: art, bars: bars)
                        .id(model.ground).transition(.opacity)
                } else {
                    YardView(yard: yard, words: Words(language), language: language, art: art, bars: bars)
                }
            }
            .animation(.easeOut(duration: 0.25), value: place.painter(for: diorama?.model) == nil)
            .overlay { AwayStrips(away: away, top: self.bars.top, art: art) }
        case .road(let lines): RoadView(lines: lines, map: TableWords(screen.chrome.language).map, openMap: openMap)
        case nil: PlaceholderPage(mark: .landPlot, word: screen.chrome.tabs.where)
        }
    }
}

/// The yard, north up, its plan filling the whole page edge to edge, under the bars' glass; a pinch
/// zooms it up to three times, a drag pans it, a double tap brings it back. Faces and names stop
/// growing at 48 points, however close the plan is.
struct YardView: View {
    let yard: Yard
    let words: Words
    let language: String
    let art: ArtCache?
    /// Where the top bar ends and the dock begins, in the window: someone at the yard's edge scrolls clear of them.
    var bars: (top: CGFloat, dock: CGFloat) = (0, 0)
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        GeometryReader { space in
            // Clamped while the fingers move too: never smaller than the page, never past three times.
            let scale = fit(space.size) * min(max(zoom * pinch, 1), 3)
            let (width, height) = (bounds.width, bounds.height)
            ScrollView([.horizontal, .vertical]) {
                // The yard at its own size, centred on the page when it is smaller than the page.
                YardDrawing(
                    yard: yard, scale: scale, shift: CGPoint(x: -bounds.minX, y: -bounds.minY), words: words, language: language, art: art
                )
                .frame(width: width * scale, height: height * scale, alignment: .topLeading)
                .frame(width: max(width * scale, space.size.width), height: max(height * scale, space.size.height))
            }
            .scrollIndicators(.hidden)
            .contentMargins(.top, margins(space).top, for: .scrollContent)
            .contentMargins(.bottom, margins(space).bottom, for: .scrollContent)
            // Opens on the player, wherever the yard puts them.
            .defaultScrollAnchor(
                UnitPoint(x: (yard.me.x - bounds.minX) / max(bounds.width, 1), y: (yard.me.y - bounds.minY) / max(bounds.height, 1))
            )
            .background(Theme.ground)
            .gesture(
                MagnifyGesture().updating($pinch) { value, state, _ in state = value.magnification }
                    .onEnded { zoom = min(max(zoom * $0.magnification, 1), 3) }
            )
            .onTapGesture(count: 2) { withAnimation(.easeOut(duration: 0.25)) { zoom = 1 } }
        }
        // The page's whole height, under the top bar and the dock: no edge of ground around the plan.
        .ignoresSafeArea()
        .accessibilityIdentifier("where.yard")
    }

    /// The bars' room at either end, so the first and the last of the yard can be seen between them.
    private func margins(_ space: GeometryProxy) -> (top: CGFloat, bottom: CGFloat) {
        let page = space.frame(in: .global)
        guard bars.dock > 0 else { return (0, 0) }
        return (max(0, bars.top - page.minY), max(0, page.maxY - bars.dock))
    }

    /// Points per foot: the plan covers the whole page (it may run past it, to scroll), and never so
    /// small that a face is less than the 3.8 feet the screen placed the names around.
    private func fit(_ size: CGSize) -> CGFloat {
        guard bounds.width > 0, bounds.height > 0 else { return YardDrawing.footForFace }
        // With no plan there is nothing to fill with: the marks fit the page, as before.
        guard yard.underlay != nil else {
            return max(YardDrawing.footForFace, min((size.width - 24) / bounds.width, (size.height - 180) / bounds.height))
        }
        return max(YardDrawing.footForFace, size.width / bounds.width, size.height / bounds.height)
    }

    /// The plan, in the yard's feet, when there is one: marks past its edge are drawn on its edge.
    /// With no plan, the yard's marks.
    private var bounds: CGRect {
        guard let plan = yard.underlay else { return CGRect(x: 0, y: 0, width: yard.width, height: yard.height) }
        return CGRect(x: plan.x, y: plan.y, width: plan.width, height: plan.height)
    }
}

/// What the yard holds, each at its place in feet times `scale`.
struct YardDrawing: View {
    let yard: Yard
    let scale: CGFloat
    /// Feet added to every place, so a plan that reaches past the yard's top left is drawn whole.
    let shift: CGPoint
    let words: Words
    let language: String
    let art: ArtCache?

    /// Points per foot at which a 40 point face is the 3.8 feet the screen kept clear for it.
    static let footForFace: CGFloat = 40 / 3.8
    /// The largest a face is drawn: a small room fills the page at a scale that would blow its marks up.
    static let largestFace: CGFloat = 48
    /// Points per foot for faces, names and the room between them: the plan's own, up to the largest face.
    static func markScale(_ scale: CGFloat) -> CGFloat { min(scale, largestFace / 3.8) }
    var marks: CGFloat { Self.markScale(scale) }
    /// A face as wide as the mark the screen placed names around, and names as tall as it sized them.
    var face: CGFloat { 3.8 * marks }
    /// Names follow the phone's text size too, on top of the zoom (spec E1).
    @ScaledMetric(relativeTo: .caption) private var textScale: CGFloat = 1
    var nameSize: CGFloat { 1.3 * marks * 0.85 * textScale }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let plan = yard.underlay {
                PlanImage(plan: plan, art: art)
                    .frame(width: plan.width * scale, height: plan.height * scale)
                    .offset(x: (plan.x + shift.x) * scale, y: (plan.y + shift.y) * scale)
            }
            if yard.walk > 0 { walkRing }
            ForEach(yard.who.filter { $0.way != nil }, id: \.handle) { wayTaken($0) }
            ForEach(Array(yard.anchors.enumerated()), id: \.offset) { _, anchor in
                Circle().fill(Theme.ink3).frame(width: 7, height: 7).position(at(anchor.x, anchor.y))
                    .accessibilityLabel(anchor.name)
                label(
                    anchor.label, of: (anchor.x, anchor.y), text: anchor.name, color: Theme.ink3, font: .system(size: nameSize))
            }
            ForEach(yard.marks ?? [], id: \.handle) { sign($0) }
            // Whoever is inside another lies over them.
            ForEach(yard.who.filter { $0.changed?.inside == nil } + yard.who.filter { $0.changed?.inside != nil }, id: \.handle) {
                token($0)
            }
            token(yard.me)
        }
    }

    /// "You can get here this turn": the reach as a ring with its line under it, as the page draws it;
    /// moving is still chosen in the dock (P2).
    @ViewBuilder private var walkRing: some View {
        let size = yard.walk * 2 * scale
        Circle().strokeBorder(Theme.accent.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            .background(Circle().fill(Theme.accent.opacity(0.06)))
            .frame(width: size, height: size)
            .position(at(yard.me.x, yard.me.y))
            .accessibilityHidden(true)
        Text(words.text("ui.page.walk")).font(.system(size: nameSize, weight: .semibold)).foregroundStyle(Theme.accent)
            .fixedSize()
            .padding(.horizontal, 3)
            .background(Theme.ground.opacity(0.78), in: Capsule())
            .position(at(yard.me.x, yard.me.y + yard.walk + 1.2))
    }

    private func token(_ token: YardToken) -> some View {
        let gone = token.cls.contains("gone") || token.cls.contains("down")
        let face = self.face * (token.changed?.times ?? 1)
        return Group {
            if let heed = token.heed {
                HeedArrow(heed: heed, rim: face / 2, color: ring(token.cls)).position(at(token.x, token.y))
            }
            Portrait(handle: token.handle, kind: token.kind, name: token.name, size: face, art: art)
                // With no portrait, the letter of whoever they are inside must not show through theirs.
                .background(Theme.ground.opacity(token.changed?.inside == nil ? 0 : 1), in: Circle())
                .overlay(Circle().strokeBorder(ring(token.cls), lineWidth: 2.5))
                .opacity(gone ? 0.45 : 1)
                .position(at(token.x, token.y))
                .accessibilityLabel(
                    [token.title, token.cls == "me" ? words.text("ui.page.you") : nil, token.changed?.word].compactMap { $0 }
                        .joined(separator: ", ")
                )
                .accessibilityValue(TableWords(language).onTheYard(token, from: yard.me, reach: yard.walk))
            label(
                token.label, of: (token.x, token.y), text: token.label.text ?? token.name,
                color: token.cls == "me" ? Theme.accent : Theme.ink, font: .system(size: nameSize, weight: .semibold))
        }
    }

    /// The player in the accent, the party in ink, foes in harm, everyone else on a plain line (design §7.3).
    func ring(_ cls: String) -> Color {
        if cls == "me" { return Theme.accent }
        if cls.hasPrefix("party") || cls.hasPrefix("ally") { return Theme.ink }
        if cls.hasPrefix("hostile") { return Theme.harm }
        return Theme.line
    }

    /// A name on the side of its mark where the screen placed it, as far off as the mark is large: its
    /// baseline there, anchored at its start, middle or end.
    func label(_ label: Yard.Name, of mark: (x: Double, y: Double), text: String, color: Color, font: Font) -> some View {
        let place = Self.name(label, of: mark, at: at(mark.x, mark.y), scale: scale)
        // A wash of paper behind each name, so it reads on the painted plan.
        return Text(text).font(font).foregroundStyle(color).fixedSize()
            .padding(.horizontal, 3)
            .background(Theme.ground.opacity(yard.underlay == nil ? 0 : 0.78), in: Capsule())
            .alignmentGuide(.leading) { size in
                switch label.anchor {
                case "start": 0
                case "end": size.width
                default: size.width / 2
                }
            }
            .alignmentGuide(.top) { $0[.lastTextBaseline] }
            .offset(x: place.x, y: place.y)
            .accessibilityHidden(true)
    }

    /// Where a name goes in points, from where its mark is drawn.
    static func name(_ label: Yard.Name, of mark: (x: Double, y: Double), at point: CGPoint, scale: CGFloat) -> CGPoint {
        let marks = markScale(scale)
        return CGPoint(x: point.x + (label.x - mark.x) * marks, y: point.y + (label.y - mark.y) * marks)
    }

    func at(_ x: Double, _ y: Double) -> CGPoint {
        let (x, y) = inside(x, y)
        return CGPoint(x: (x + shift.x) * scale, y: (y + shift.y) * scale)
    }

    /// A place past the plan's edge, drawn on the edge (two feet in), never over bare ground.
    private func inside(_ x: Double, _ y: Double) -> (Double, Double) {
        guard let plan = yard.underlay else { return (x, y) }
        let margin = 2.0
        return (
            min(max(x, plan.x + margin), plan.x + plan.width - margin), min(max(y, plan.y + margin), plan.y + plan.height - margin)
        )
    }
}

/// The place's painted plan: its dark sheet in the dark, else the light one, dimmed in the dark.
struct PlanImage: View {
    let plan: Yard.Underlay
    let art: ArtCache?
    @Environment(\.colorScheme) private var scheme
    @State private var image: CGImage?
    @State private var shown: String?
    @Environment(\.artAsk) private var ask

    var body: some View {
        let path = scheme == .dark ? plan.dark ?? plan.light : plan.light
        Group {
            if let image {
                Image(decorative: image, scale: 1).resizable()
                    .brightness(scheme == .dark && plan.dark == nil ? -0.35 : 0)
            } else {
                Color.clear
            }
        }
        .accessibilityHidden(true)
        .task(id: "\(path)#\(ask)") {
            if shown != path { (image, shown) = (nil, nil) }
            guard image == nil, let art else { return }
            let loaded = try? await art.image(path, pixels: ArtAhead.planPixels)
            // A place or theme that changed meanwhile cancelled this load: its plan must not land.
            guard !Task.isCancelled, let loaded else { return }
            (image, shown) = (loaded, path)
        }
    }
}

/// On the road, with no place: the road's lines as the table wrote them, and a way to the map (P2).
struct RoadView: View {
    let lines: [String]
    let map: String
    let openMap: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Mark.footprints.image.resizable().frame(width: 28, height: 28).foregroundStyle(Theme.ink3)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line).font(Typeface.narration).foregroundStyle(Theme.ink)
                }
                Button(action: openMap) {
                    Label {
                        Text(map)
                    } icon: {
                        Mark.map.image.resizable().frame(width: 20, height: 20)
                    }
                    .font(.headline)
                }
                .foregroundStyle(Theme.accent)
                .padding(.top, 8)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("where.road")
    }
}
