import AVFoundation
import SwiftUI
import TableLink
import TableUI
import UIKit

/// Table link (design §7.6, spec §5.3): one button to scan the square code the Mac shows, and Last
/// table when there was one. No field: a link is never typed or pasted here (L6).
struct LinkScreen: View {
    let lastTable: TableLink?
    let sit: (TableLink) -> Void
    let settings: () -> Void
    @State private var scanning = false
    /// The table a scan found: the player sits once the camera has closed.
    @State private var found: TableLink?
    @State private var refused = Camera.refused
    @Environment(\.scenePhase) private var phase
    private let words = Words.current

    var body: some View {
        VStack(spacing: 18) {
            top
            Spacer()
            Text(words.appName).font(Typeface.titleSmall).foregroundStyle(Theme.ink)
            Text(refused ? words.cameraNeeded : words.scanLine).font(Typeface.line).foregroundStyle(Theme.ink2)
                .multilineTextAlignment(.center).accessibilityIdentifier("link.line")
            Spacer()
            scanButton
            if let lastTable {
                Button("\(words.lastTable): \(lastTable.name)") { sit(lastTable) }
                    .font(.body.weight(.semibold)).foregroundStyle(Theme.accent).frame(minHeight: 44)
                    .accessibilityIdentifier("link.last")
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
        .background(Theme.ground.ignoresSafeArea())
        // Back from the phone's Settings with the camera allowed: the screen is as it was.
        .onChange(of: phase) { _, now in
            if now == .active, refused { refused = Camera.status != .authorized }
        }
        .fullScreenCover(isPresented: $scanning, onDismiss: sitFound) { scanner }
    }

    private var top: some View {
        HStack {
            Spacer()
            Button(action: settings) {
                Label(words.settings.title, systemImage: "gearshape").font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(Theme.ink)
            .accessibilityIdentifier("link.settings")
        }
    }

    /// "Scan the code", or "Allow the camera" once the camera was refused (L4).
    private var scanButton: some View {
        Button {
            if refused { openSettings() } else { scan() }
        } label: {
            Text(refused ? words.allowCamera : words.scan).font(.headline).frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(Theme.onAccent).background(Theme.accent, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(refused ? "camera.allow" : "link.scan")
    }

    private var scanner: some View {
        ScannerScreen(words: words) { link in
            found = link
            scanning = false
        } cancel: {
            scanning = false
        }
    }

    private func sitFound() {
        guard let link = found else { return }
        found = nil
        sit(link)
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
