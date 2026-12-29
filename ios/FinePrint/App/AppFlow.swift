import SignIn
import SwiftUI
import TableLink

/// Where the app is (spec §5.1): signed out on Sign in, signed in on Table link, or at a table. A link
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
    /// The last table's link, in the Keychain with its tokens (system design §9).
    private(set) var lastTable: TableLink?
    private let store: SecretStore

    init(store: SecretStore = Hooks.store()) {
        self.store = store
        account = Account(session: SignInSession(store: store), models: Hooks.models())
        Self.forgetOldLink(store: store)
        lastTable = store.get(.lastTable).flatMap(TableLink.init)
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

    /// The offered link's question shows once signed in, at a table too: while signed out it waits (A2).
    var asking: Bool { offered != nil && account.status == .signedIn }

    func open(_ url: URL) {
        // Another URL leaves a waiting link as it is.
        if let link = TableLink(url.absoluteString) { offered = link }
    }

    /// Sits the player at `link`; at another table, that one is left first (A2).
    func sit(at link: TableLink) {
        offered = nil
        table?.stop()
        try? store.set(.lastTable, link.text)
        lastTable = link
        table = TableStore(link: link, account: account)
    }

    /// Back to Table link at once (F2); the table on the Mac waits, and Last table comes back to it.
    func leave() {
        table?.stop()
        table = nil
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
