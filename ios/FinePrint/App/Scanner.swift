import SwiftUI
import TableLink
import TableUI
import VisionKit

/// The camera inside the app (spec L2): four corners of a frame, "Point the camera at your Mac's
/// screen.", Cancel. A code that holds a table link sits the player at once; any other code is passed
/// over without a word, and the camera stays open.
struct ScannerScreen: View {
    let words: Words
    let found: (TableLink) -> Void
    let cancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let scans = Hooks.scans {
                // A UI test feeds what the camera would read (the simulator has none).
                VStack {
                    ForEach(Array(scans.enumerated()), id: \.offset) { index, payload in
                        Button("feed \(index)") { read(payload) }.accessibilityIdentifier("scanner.feed.\(index)")
                    }
                }
            } else if DataScannerViewController.isSupported {
                QRScanner(read: read).ignoresSafeArea()
            }
            VStack(spacing: 24) {
                Spacer()
                Corners().stroke(.white, style: StrokeStyle(lineWidth: 4, lineCap: .round)).frame(width: 240, height: 240)
                Text(words.pointCamera).font(.headline).foregroundStyle(.white).multilineTextAlignment(.center)
                Spacer()
                Button(words.cancel, action: cancel).font(.headline).foregroundStyle(.white).frame(minHeight: 44)
                    .accessibilityIdentifier("scanner.cancel")
            }
            .padding(24)
            .allowsHitTesting(true)
        }
    }

    private func read(_ payload: String) {
        if let link = TableLink(payload) { found(link) }
    }
}

/// The four corners of the frame the code goes in.
struct Corners: Shape {
    func path(in rect: CGRect) -> Path {
        let arm = rect.width * 0.18
        var path = Path()
        for (corner, horizontal, vertical) in [
            (CGPoint(x: rect.minX, y: rect.minY), arm, arm), (CGPoint(x: rect.maxX, y: rect.minY), -arm, arm),
            (CGPoint(x: rect.minX, y: rect.maxY), arm, -arm), (CGPoint(x: rect.maxX, y: rect.maxY), -arm, -arm),
        ] {
            path.move(to: CGPoint(x: corner.x + horizontal, y: corner.y))
            path.addLine(to: corner)
            path.addLine(to: CGPoint(x: corner.x, y: corner.y + vertical))
        }
        return path
    }
}

/// VisionKit's scanner for QR codes only; every code it reads goes to `read`.
struct QRScanner: UIViewControllerRepresentable {
    let read: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])], qualityLevel: .balanced, recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false, isHighlightingEnabled: false)
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(read: read) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let read: (String) -> Void

        init(read: @escaping (String) -> Void) {
            self.read = read
        }

        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let code) in items {
                if let text = code.payloadStringValue { read(text) }
            }
        }
    }
}
