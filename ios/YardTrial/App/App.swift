import SwiftUI

@main
struct YardTrialApp: App {
    var body: some Scene { WindowGroup { TrialPage() } }
}

struct TrialPage: View {
    @State private var trial = Trial()
    @State private var canvas = YardLayerView(frame: .zero)
    @State private var moved = CGSize.zero
    @State private var zoomed: Float?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { g in
            ZStack {
                YardCanvas(trial: trial, view: canvas)
                Tokens(camera: trial.frame.camera)
            }
            .contentShape(Rectangle())
            .gesture(drag.simultaneously(with: pinch))
            .onChange(of: g.size, initial: true) { trial.size(g.size) }
        }
        .ignoresSafeArea()
        .overlay(alignment: .bottom) { controls }
        .onChange(of: scheme, initial: true) { trial.frame.dark = scheme == .dark }
        .task { if CommandLine.arguments.contains("--measure") { await trial.measure(canvas) } }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { v in
                trial.drag(CGSize(width: v.translation.width - moved.width, height: v.translation.height - moved.height))
                moved = v.translation
            }
            .onEnded { v in
                moved = .zero
                trial.let_go(v.velocity)
            }
    }
    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { v in
                let from = zoomed ?? trial.frame.camera.zoom
                zoomed = from
                trial.zoom(from * Float(v.magnification))
            }
            .onEnded { _ in zoomed = nil }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            if !trial.report.isEmpty { Text(trial.report).font(.footnote).textSelection(.enabled) }
            if trial.measuring { Text("Меряю, не трогай экран около минуты").font(.footnote) }
            Picker("Чем рисует", selection: $trial.maker) { ForEach(Maker.allCases) { Text($0.rawValue).tag($0) } }
            Picker("Час", selection: $trial.frame.hour) { ForEach(YardHour.all.indices, id: \.self) { Text(YardHour.all[$0].name).tag($0) } }
            HStack {
                Button(trial.fromSide ? "Сверху" : "Сбоку") { trial.flip() }
                Spacer()
                Button("Замерить") { Task { await trial.measure(canvas) } }
            }
            .buttonStyle(.glass)
        }
        .pickerStyle(.segmented)
        .disabled(trial.measuring)
        .padding(14)
        .glassEffect(in: .rect(cornerRadius: 24))
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
    }
}

/// Everyone on the ground: a thick round portrait and a name, placed by the picture's own camera.
struct Tokens: View {
    let camera: YardCamera
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ForEach(Person.fight.sorted { $0.at.y > $1.at.y }) { p in
            let up = 0.74 * camera.ease, c = camera.point(p.at.x, p.at.y, up), one = camera.point(p.at.x + 1, p.at.y, up).x - c.x
            let r = one * (p.side == .foe ? 1.8 : 1.955), flat = CGFloat(sin(camera.pitch))
            let thick = CGFloat(0.6 * camera.ease * cos(camera.pitch)) * one
            let rim = p.down ? Color(white: 0.6) : p.side == .you ? Color(red: 0.69, green: 0.27, blue: 0.06) : p.side == .foe ? Color(red: 0.68, green: 0.13, blue: 0.1) : scheme == .dark ? .white : Color(white: 0.1)
            ZStack {
                Ellipse().fill(.black.opacity(0.28)).frame(width: r * 2.3, height: r * 2.3 * flat).blur(radius: r * 0.12).offset(x: r * 0.1, y: thick + r * 0.05)
                Ellipse().fill(rim).frame(width: r * 2, height: r * 2 * flat).offset(y: thick)
                Ellipse().fill(rim).brightness(-0.08).frame(width: r * 2, height: r * 2 * flat).offset(y: thick / 2)
                Faces.image(p.face).resizable().scaledToFill().grayscale(p.down ? 1 : 0).frame(width: r * 2, height: r * 2).clipShape(Circle())
                    .overlay(Circle().strokeBorder(rim, lineWidth: r * 0.15)).scaleEffect(y: flat)
                Text(p.id).font(.caption.weight(.semibold)).padding(.horizontal, 6).padding(.vertical, 2).background(.background.opacity(0.85), in: .capsule)
                    .fixedSize().offset(y: r * flat + thick + 12)
            }
            .position(c)
        }
        .allowsHitTesting(false)
    }
}

@MainActor
enum Faces {
    private static var made: [String: Image] = [:]
    static func image(_ name: String) -> Image {
        if let i = made[name] { return i }
        let i = UIImage(contentsOfFile: YardModel.asset("f-\(name).webp").path()).map(Image.init(uiImage:)) ?? Image(systemName: "person")
        made[name] = i
        return i
    }
}
