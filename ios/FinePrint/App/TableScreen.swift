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
        .onChange(of: phase) { _, now in
            // Back from the lock screen: a page whose web process iOS ended while away is loaded
            // again; one that still answers has already resumed its own socket.
            guard now == .active else { return }
            Task {
                if (try? await page.callJavaScript("return document.readyState")) == nil { page.load(URLRequest(url: link.pageURL)) }
            }
        }
    }
}
