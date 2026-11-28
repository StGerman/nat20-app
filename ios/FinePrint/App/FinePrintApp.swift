import SwiftUI
import TableLink

@main
struct FinePrintApp: App {
    @State private var account = Account()
    /// The table the player sits at, or nil on the connect screen.
    @State private var table: TableLink?
    /// The last table's link, so the app can sit down again after a restart. Its tokens live only as long as that run.
    @AppStorage("table") private var kept = ""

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
                if let link = TableLink(url.absoluteString) { sit(at: link) }
            }
        }
    }

    private func sit(at link: TableLink) {
        kept = link.text
        table = link
    }
}
