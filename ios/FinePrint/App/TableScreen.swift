import SwiftUI
import TableLink
import WebKit

/// The table: its page, served by the table on the Mac, in one WebView. The page holds the seat
/// wire itself, and comes back and resumes when its socket drops (nat20-table `page/main.ts`).
struct TableScreen: View {
    let link: TableLink
    let leave: () -> Void

    @State private var page = WebPage()
    @Environment(\.scenePhase) private var phase
    private let words = Words.current

    var body: some View {
        NavigationStack {
            WebView(page)
                .ignoresSafeArea(edges: .bottom)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(words.leave, systemImage: "chevron.backward") { leave() }
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear { page.load(URLRequest(url: link.pageURL)) }
        // A page that never came (the Mac was not ready) is tried again every few seconds.
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                await reloadIfGone()
            }
        }
        .onChange(of: phase) { _, now in
            // Back from the lock screen: a page whose web process iOS ended while away is loaded
            // again; one that still answers has already resumed its own socket.
            guard now == .active else { return }
            Task { await reloadIfGone() }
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
