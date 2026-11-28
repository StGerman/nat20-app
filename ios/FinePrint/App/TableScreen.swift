import Relay
import SwiftUI
import TableLink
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
    @Environment(\.scenePhase) private var phase
    private let words = Words.current

    var body: some View {
        NavigationStack {
            WebView(page)
                .ignoresSafeArea(edges: .bottom)
                .safeAreaInset(edge: .top) { notice }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(words.leave, systemImage: "chevron.backward") { leave() }
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            page.load(URLRequest(url: link.pageURL))
            let carrier = carrier ?? Carrier(link: link, account: account)
            self.carrier = carrier
            carrier.phase(.active)
        }
        .onDisappear { carrier?.stop() }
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
            .background(.yellow.opacity(0.25))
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
        let origin = "\(link.pageURL.scheme ?? "http")://\(link.host):\(link.port)"
        let here = try? await page.callJavaScript("return location.origin") as? String
        if here != origin { page.load(URLRequest(url: link.pageURL)) }
    }
}
