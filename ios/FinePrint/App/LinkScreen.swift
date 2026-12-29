import AVFoundation
import SwiftUI
import TableLink
import TableUI
import UIKit

/// Table link (design §7.6, spec §5.3): one button to scan the round code the Mac shows, and Last
/// table when there was one. No field: a link is never typed or pasted here (L6).
struct LinkScreen: View {
    let lastTable: TableLink?
    let sit: (TableLink) -> Void
    let settings: () -> Void
    /// The way back to Your stories, when there are any.
    var back: (() -> Void)?
    @State private var scanning = false
    /// The table a scan found: the player sits once the camera has closed.
    @State private var found: TableLink?
    @State private var refused = Camera.refused
    @Environment(\.scenePhase) private var phase
    private let words = Words.current

    /// A table was chosen and the phone is on its way to it: the hairline draws.
    @State private var reaching = false

    var body: some View {
        TitlePage(name: words.appName, line: refused ? words.cameraNeeded : words.scanLine, busy: reaching) {
            VStack(spacing: 6) {
                scanButton
                if let lastTable {
                    Button("\(words.lastTable): \(lastTable.name)") { reach(lastTable) }
                        .font(.body.weight(.semibold)).foregroundStyle(Theme.accent).frame(minHeight: 44)
                        .accessibilityIdentifier("link.last")
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .overlay(alignment: .topTrailing) { SettingsButton(settings: settings).padding(.horizontal, 12) }
        .overlay(alignment: .topLeading) { goBack.padding(.horizontal, 12) }
        // Back from the phone's Settings with the camera allowed: the screen is as it was.
        .onChange(of: phase) { _, now in
            if now == .active, refused { refused = Camera.status != .authorized }
        }
        .fullScreenCover(isPresented: $scanning, onDismiss: sitFound) { scanner }
    }

    @ViewBuilder private var goBack: some View {
        if let back {
            Button(action: back) {
                Image(systemName: "chevron.backward").font(.body.weight(.semibold)).frame(width: 44, height: 44)
            }
            .foregroundStyle(Theme.ink)
            .glassButton(in: Circle())
            .accessibilityLabel(words.stories.back)
            .accessibilityIdentifier("link.back")
        }
    }

    private func reach(_ link: TableLink) {
        reaching = true
        sit(link)
    }

    /// "Scan the code", or "Allow the camera" once the camera was refused (L4).
    private var scanButton: some View {
        Button {
            if refused { openSettings() } else { scan() }
        } label: {
            Text(refused ? words.allowCamera : words.scan).font(.headline).frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(Theme.onAccent).background(Theme.accent, in: Capsule())
        }
        .buttonStyle(PressStyle(in: Capsule(), on: .other))
        .accessibilityIdentifier(refused ? "camera.allow" : "link.scan")
    }

    private var scanner: some View {
        ScannerScreen(words: words) { link in
            Hand.phone.feel(.code)
            found = link
            scanning = false
        } cancel: {
            scanning = false
        }
    }

    private func sitFound() {
        guard let link = found else { return }
        found = nil
        reach(link)
    }

    /// Opens the camera, asking for it the first time; refused, the screen says why (L4).
    private func scan() {
        switch Camera.status {
        case .authorized: scanning = true
        case .notDetermined:
            Task {
                let allowed = await AVCaptureDevice.requestAccess(for: .video)
                if allowed { scanning = true } else { refused = true }
            }
        default: refused = true
        }
    }

    /// The phone's Settings page for Fine Print.
    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

/// Settings, at the top right of the screens before a table.
struct SettingsButton: View {
    let settings: () -> Void

    var body: some View {
        Button(action: settings) {
            Label(Words.current.settings.title, systemImage: "gearshape").font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14).frame(height: 44)
        }
        .foregroundStyle(Theme.ink)
        .glassButton(in: Capsule())
        .accessibilityIdentifier("link.settings")
    }
}

/// The camera's permission, which a UI test may set (system design §4.4).
enum Camera {
    static var refused: Bool { status == .denied || status == .restricted }

    static var status: AVAuthorizationStatus {
        switch Hooks.camera {
        case "denied": .denied
        case "authorized": .authorized
        default: AVCaptureDevice.authorizationStatus(for: .video)
        }
    }
}
