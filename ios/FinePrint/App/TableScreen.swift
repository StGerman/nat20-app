import Relay
import SwiftUI
import TableLink
import UIKit
import WebKit

/// The table: its page, served by the table on the Mac, in one WebView. The page holds the seat
/// wire itself, and comes back and resumes when its socket drops (nat20-table `page/main.ts`).
struct TableScreen: View {
    let link: TableLink
    let account: Account
    let leave: () -> Void
    /// Made once, when the screen appears: SwiftUI runs `init` again on every parent update.
    @State private var carrier: Carrier?

    @State private var page = WebPage()
    /// The page's address, with the screen's insets.
    @State private var address: URL?
    @Environment(\.scenePhase) private var phase
    private let words = Words.current

    var body: some View {
        GeometryReader { geometry in
            screen
                .onAppear { sitDown(insets: geometry.safeAreaInsets) }
        }
        // At the table the phone does not lock by itself: a locked phone pauses the table.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            carrier?.stop()
        }
        .onChange(of: carrier?.state) { _, now in
            // The phone found itself signed out (a refused refresh): the account says so too.
            if now == .signedOut { Task { await account.check() } }
        }
        .onChange(of: account.status) { _, now in
            if now == .signedIn { carrier?.signedIn() }
        }
        // A page that never came (the Mac was not ready) is tried again every few seconds.
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                await reloadIfGone()
            }
        }
        .onChange(of: phase) { _, now in
            carrier?.phase(now)
            // Back from the lock screen: a page whose web process iOS ended while away is loaded
            // again; one that still answers has already resumed its own socket.
            guard now == .active else { return }
            Task { await reloadIfGone() }
        }
    }

    /// The page fills the whole screen and keeps its own controls out of the notch and the home bar
    /// (the app passes their sizes, `top` and `bottom`); the app's one control, «leave», stands at the top
    /// left, where the page's top bar makes room for it (`app=fineprint`), and a line under it when the
    /// phone can't carry the table's calls.
    private var screen: some View {
        ZStack(alignment: .topLeading) {
            WebView(page)
                .ignoresSafeArea()
            // The size of the page's own glass pills, at the height of its top bar.
            Button(action: leave) {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.18)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(words.leave)
            .padding(.leading, 16)
            .padding(.top, 14)
            notice
                .padding(.horizontal, 16)
                .padding(.top, 70)
        }
    }

    /// Loads the page with the screen's insets, and starts carrying the table's calls.
    private func sitDown(insets: EdgeInsets) {
        var parts = URLComponents(url: link.pageURL, resolvingAgainstBaseURL: false)
        parts?.queryItems?.append(contentsOf: [
            URLQueryItem(name: "top", value: String(Int(insets.top.rounded()))),
            URLQueryItem(name: "bottom", value: String(Int(insets.bottom.rounded()))),
        ])
        let address = parts?.url ?? link.pageURL
        self.address = address
        page.load(URLRequest(url: address))
        let carrier = carrier ?? Carrier(link: link, account: account)
        self.carrier = carrier
        carrier.phase(.active)
    }

    /// One line over the page when the phone cannot carry the table's calls; nothing when it can.
    @ViewBuilder private var notice: some View {
        if let carrier, carrier.carries, let line = line(carrier.state) {
            VStack(spacing: 8) {
                Text(line).font(.callout)
                if carrier.state == .signedOut, account.status != .signingIn {
                    Button(words.signIn) { account.signIn() }.buttonStyle(.borderedProminent)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(.yellow.opacity(0.25), in: RoundedRectangle(cornerRadius: 16))
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func line(_ state: Relay.RelayClient.State) -> String? {
        switch state {
        case .ready, .connecting: return nil
        case .offline: return words.noTable
        case .signedOut: return words.phoneSignedOut
        case .replaced: return words.otherPhone
        case .refused: return words.oldApp
        }
    }

    /// Loads the table's page again when it is not there: its web process ended while away, or its
    /// first load failed (the Mac was not ready). A page that is there has resumed its own socket.
    private func reloadIfGone() async {
        let here = try? await page.callJavaScript("return location.origin") as? String
        if here != Self.origin(of: link.pageURL) { page.load(URLRequest(url: address ?? link.pageURL)) }
    }

    /// The page's origin as a browser writes it: host in lower case, the scheme's default port left out.
    static func origin(of url: URL) -> String? {
        guard let scheme = url.scheme?.lowercased(), let name = url.host()?.lowercased() else { return nil }
        let host = name.contains(":") ? "[\(name)]" : name
        let defaults = ["http": 80, "https": 443]
        guard let port = url.port, port != defaults[scheme] else { return "\(scheme)://\(host)" }
        return "\(scheme)://\(host):\(port)"
    }
}
