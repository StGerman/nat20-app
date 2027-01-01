import SignIn
import Stories
import SwiftUI
import TableLink

/// Where the app is (spec §5.1): signed out on Sign in, signed in on Your stories or Table link, or at a table. A link
/// opened from another app waits behind the sign-in and asks first (A2); a relaunch never sits down by
/// itself (A3).
@MainActor @Observable
final class AppFlow {
    enum Place: Equatable {
        case starting, signedOut, link
        case table(TableStore)
    }

    let account: Account
    private(set) var table: TableStore?
    /// A link opened from another app, waiting for the player's yes: a table the phone sits at runs its
    /// model calls on the player's ChatGPT, so nobody else's link may start that on its own.
    var offered: TableLink?
    /// The player asked for a new story: Table link stands over Your stories.
    var scanning = false
    /// The stories this phone sat at.
    let shelf: Shelf
    /// A story on its way back, or why it did not open.
    let back = GoingBack()

    init(store: SecretStore = Hooks.store()) {
        account = Account(session: SignInSession(store: store), models: Hooks.models())
        Self.forgetOldLink(store: store)
        shelf = Shelf(store: store, folder: Hooks.stories())
    }

    /// At a table the player stays there signed out, under the notice (spec §5.1); elsewhere the link
    /// screen is never shown signed out (A1).
    var place: Place {
        if let table { return .table(table) }
        switch account.status {
        case .unknown: return .starting
        case .signedIn: return .link
        case .signedOut, .signingIn, .failed: return .signedOut
        }
    }

    /// The story on the page: the one chosen, else the one played last (Y1).
    var page: Story? {
        shelf.list.stories.first { $0.id == back.story } ?? shelf.list.stories.first
    }

    /// The offered link's question shows once signed in, at a table too: while signed out it waits (A2).
    var asking: Bool { offered != nil && account.status == .signedIn }

    func open(_ url: URL) {
        // Another URL leaves a waiting link as it is.
        if let link = TableLink(url.absoluteString) { offered = link }
    }

    /// Sits the player at `link`; at another table, that one is left first (A2).
    func sit(at link: TableLink) {
        (offered, scanning) = (nil, false)
        back.forget()
        close()
        shelf.sat(at: link)
        table = TableStore(link: link, account: account, shelf: shelf)
    }

    /// Opens the table of a story the phone kept. The page stays until the table shows something (Y3).
    func goBack(to id: Story.ID) {
        guard let link = shelf.link(of: id) else { return }
        back.start(id, TableStore(link: link, account: account, shelf: shelf)) { [weak self] in self?.table = $0 }
    }

    /// The adventure that follows at the table on the screen (CON-156): a new table by the same link, as the run is
    /// another. The one that ended keeps its last screen, the title page, until the new one shows something;
    /// when it does not open, Your stories says why on the story's page.
    func goOn() {
        guard let table, !back.opening else { return }
        guard let id = shelf.story(at: table.link) else { return sit(at: table.link) }
        close()
        back.start(id, TableStore(link: table.link, account: account, shelf: shelf)) { [weak self] in
            self?.table = $0
        } failed: { [weak self] in
            self?.table = nil
        }
    }

    /// The player took a story off the list.
    func takeOff(_ id: Story.ID) {
        back.forget()
        shelf.remove(id)
    }

    /// Back to Your stories at once (F2); the table on the Mac waits, and Continue comes back to it.
    func leave() {
        // The next adventure may be on its way: it does not come after a player who left.
        back.forget()
        close()
        table = nil
    }

    /// To Table link for another story, from Your stories or from a table that has none left (Y6).
    func newStory() {
        leave()
        scanning = true
    }

    private func close() {
        guard let table else { return }
        shelf.left(table.screen, at: table.link)
        table.stop()
    }

    /// The link used to sit in `UserDefaults` with its tokens; it moves to the Keychain (system design §9).
    private static func forgetOldLink(store: SecretStore) {
        let defaults = UserDefaults.standard
        guard let old = defaults.string(forKey: "table") else { return }
        guard store.get(.lastTable) == nil, TableLink(old) != nil else {
            defaults.removeObject(forKey: "table")
            return
        }
        // A Keychain that refused keeps the old link where it was: the next launch tries again.
        do {
            try store.set(.lastTable, old)
            defaults.removeObject(forKey: "table")
        } catch {}
    }
}

extension AppFlow.Place {
    static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case (.starting, .starting), (.signedOut, .signedOut), (.link, .link): true
        case (.table(let one), .table(let other)): one === other
        default: false
        }
    }
}
