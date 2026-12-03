import SwiftUI
import TableLink

@main
struct FinePrintApp: App {
    @State private var account = Account()
    /// The table the player sits at, or nil on the connect screen.
    @State private var table: TableLink?
    /// The last table's link, so the app can sit down again after a restart. Its tokens live only as long as that run.
    @AppStorage("table") private var kept = ""
    /// A link opened from another app, waiting for the player's yes: a table the phone sits at runs its
    /// model calls on the player's ChatGPT, so nobody else's link may start that on its own.
    @State private var offered: TableLink?
    private let words = Words.current

    var body: some Scene {
        WindowGroup {
            Group {
                if let table {
                    // A new link is a new table: a new screen, with its own page and relay.
                    TableScreen(link: table, account: account, leave: { self.table = nil }).id(table.text)
                } else {
                    ConnectScreen(account: account, kept: TableLink(kept)) { link in sit(at: link) }
                }
            }
            .onOpenURL { url in
                offered = TableLink(url.absoluteString)
            }
            .alert(
                words.tableAt, isPresented: Binding(get: { offered != nil }, set: { if !$0 { offered = nil } }),
                presenting: offered
            ) { link in
                Button(words.sitDown) { sit(at: link) }
                Button(words.cancel, role: .cancel) {}
            } message: { _ in
                Text(words.linkFromOutside)
            }
        }
    }

    private func sit(at link: TableLink) {
        kept = link.text
        table = link
    }
}
