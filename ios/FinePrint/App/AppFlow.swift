import Cloud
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
    /// The player asked for a new story: the page to choose one stands over Your stories.
    var choosing = false
    /// The player is to scan a code: Table link stands over Your stories, and over the page to choose one.
    var scanning = false
    /// The stories this phone sat at.
    let shelf: Shelf
    /// A story on its way back, or why it did not open.
    let back = GoingBack()
    /// The page to begin a story in the cloud, for the player who is signed in; nil where there is no lobby.
    private(set) var chooser: Chooser?
    /// How many stories in the cloud were deleted here: a list asked for before the last of them is old.
    private var deleted = 0
    /// How many players have left this phone: what was begun for one before the last is not done to the next.
    private var gone = 0

    init(store: SecretStore = Hooks.store()) {
        let cloud = Hooks.lobby().map { CloudAccount(store: store, lobby: $0) }
        account = Account(session: SignInSession(store: store, tokens: Hooks.tokens()), cloud: cloud, models: Hooks.models())
        chooser = cloud.map { Chooser(cloud: $0) }
        Self.forgetOldLink(store: store)
        shelf = Shelf(store: store, folder: Hooks.stories())
        account.signedInAnew = { [weak self] in self?.signedIn(as: $0) }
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
        (offered, scanning, choosing) = (nil, false, false)
        back.forget()
        close()
        shelf.sat(at: link)
        table = TableStore(link: link, account: account, shelf: shelf)
    }

    /// Opens the table of a story the phone kept. The page stays until the table shows something (Y3).
    func goBack(to id: Story.ID) {
        if let cloud = account.cloud, shelf.list.stories.contains(where: { $0.id == id && $0.cloud }) {
            return back.start(id) { [account, shelf] in
                try await TableStore(cloud.open(.continue(.init(story: id))), account: account, shelf: shelf)
            } arrived: { [weak self] in
                self?.table = $0
            }
        }
        guard let link = shelf.link(of: id) else { return }
        back.start(id, TableStore(link: link, account: account, shelf: shelf)) { [weak self] in self?.table = $0 }
    }

    /// The adventure that follows at the table on the screen (CON-156): a new table by the same link, as the run is
    /// another. The one that ended keeps its last screen, the title page, until the new one shows something;
    /// when it does not open, Your stories says why on the story's page.
    func goOn() {
        guard let table, !back.opening else { return }
        guard let id = table.story ?? shelf.story(at: table.link) else { return sit(at: table.link) }
        replace(table, by: table.link, for: id)
    }

    /// The table on the screen gives way to a new one at `link` as soon as that shows something.
    private func replace(_ table: TableStore, by link: TableLink, for id: Story.ID) {
        close()
        back.start(id, TableStore(link: link, cloud: table.cloud, account: account, shelf: shelf)) { [weak self] in
            self?.table = $0
        } failed: { [weak self] in
            self?.table = nil
        }
    }

    /// The table in the cloud that `table` shows does not answer. Its Machine may be gone, after half an hour with no
    /// phone say: the lobby is asked for the story, and gives it a new table when it needs one. Asked again more and
    /// more rarely, until the connection is back. What no asking brings back, a story that is gone or a player the
    /// lobby no longer knows, is said on the story's page.
    func comeBack(to table: TableStore) async {
        guard let cloud = account.cloud, let id = table.story else { return }
        var pause = Duration.seconds(5)
        while !Task.isCancelled, self.table === table, !back.opening {
            do {
                let opened = try await cloud.open(.continue(.init(story: id)))
                guard !Task.isCancelled, self.table === table, !back.opening else { return }
                if let link = TableLink(opened.link), link != table.link { return replace(table, by: link, for: id) }
            } catch {
                guard !Task.isCancelled, self.table === table, !back.opening else { return }
                let trouble = GoingBack.Trouble(error)
                if trouble == .nobody || trouble == .gone {
                    close()
                    self.table = nil
                    return back.stay(at: id, because: trouble)
                }
            }
            try? await Task.sleep(for: pause)
            pause = min(pause * 2, .seconds(60))
        }
    }

    /// Begins what is picked on the New story page: a story, or a visit to the arrivals book.
    func begin() {
        guard let chooser, let asked = chooser.asking else { return }
        // The first story is on the list before its table is on the screen: the page waits for that.
        choosing = true
        chooser.back.start(nil) { [account, shelf, cloud = chooser.cloud] in
            try await TableStore(cloud.open(asked), account: account, shelf: shelf)
        } arrived: { [weak self, weak chooser] in
            guard let self else { return }
            chooser?.begun()
            choosing = false
            table = $0
        }
    }

    /// The cloud stories as the lobby has them now; with no answer the list stays as the phone keeps it.
    func refresh() async {
        let (asked, before) = (chooser, deleted)
        // What was asked for a player who has signed out since is nobody's, and a story on its way keeps its page.
        guard asked?.back.opening != true, let cloud = account.cloud, let told = try? await cloud.stories(),
            await cloud.isOpen, asked === chooser, asked?.back.opening != true, before == deleted
        else { return }
        var stories = told.map(Story.init)
        // One that is gone stays until the player takes it off: its page says so.
        if back.trouble == .gone, let page, page.cloud, !stories.contains(where: { $0.id == page.id }) { stories.append(page) }
        shelf.agree(with: stories)
    }

    /// The player deleted a story in the cloud: it leaves the list when it is gone there. False when it is not.
    /// To a player who signed in meanwhile the answer is nothing.
    func delete(_ id: Story.ID) async -> Bool {
        let before = gone
        let answer = try? await account.cloud?.deleteStory(id)
        guard before == gone else { return true }
        guard answer != nil else { return false }
        deleted += 1
        takeOff(id)
        return true
    }

    /// The player's stories in the cloud go from the phone with them: whoever signs in next has their own. At a table
    /// on a Mac they stay, under the notice (spec §5.1).
    func signOut() {
        letGoOfPlayer()
        (choosing, scanning) = (false, false)
        account.signOut()
    }

    /// Somebody signed in. Another player than before, after a sign-in that ended by itself, does not go on with the
    /// last one's story; the same one does. The page asks for no sign-in any more.
    private func signedIn(as same: Bool) {
        if !same { return letGoOfPlayer() }
        chooseAnew()
        if back.trouble == .nobody { back.forget() }
    }

    /// Nothing of the player's cloud stays: no table or story on its way sits the next one down, and no list or page
    /// shows them another's stories and heroes.
    private func letGoOfPlayer() {
        gone += 1
        if table?.cloud != nil { leave() }
        back.forget()
        chooseAnew()
        shelf.agree(with: [])
    }

    private func chooseAnew() {
        chooser?.back.forget()
        chooser = account.cloud.map { Chooser(cloud: $0) }
    }

    /// The player deleted the account: nothing of it stays on the phone. Throws when the lobby did not answer.
    func deleteAccount() async throws {
        guard let cloud = account.cloud else { return }
        let before = gone
        try await cloud.delete()
        if before == gone { signOut() }
    }

    /// The player took a story off the list. Another one on its way goes on.
    func takeOff(_ id: Story.ID) {
        if back.story == id { back.forget() }
        shelf.remove(id)
    }

    /// Back to Your stories at once (F2); the table on the Mac waits, and Continue comes back to it.
    func leave() {
        // The next adventure may be on its way: it does not come after a player who left.
        back.forget()
        close()
        // A hero is made to be played: from the arrivals book the way goes on to the choice of a story.
        if table?.cloud == .book { choosing = true }
        table = nil
    }

    /// To another story, from Your stories or from a table that has none left (Y6): one in the cloud, or the code of
    /// one on a Mac.
    func newStory() {
        leave()
        if chooser == nil { scanning = true } else { choosing = true }
    }

    private func close() {
        guard let table else { return }
        shelf.left(table.screen, at: table.link, cloud: table.story)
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

extension TableStore {
    /// The lobby's id of the story at this table.
    var story: Story.ID? {
        if case .story(let id) = cloud { return id }
        return nil
    }

    /// The table the lobby opened.
    convenience init(_ opened: Lobby.StoryOpened, account: Account, shelf: Shelf) throws {
        guard let link = TableLink(opened.link) else { throw LobbyFailure.unreadable(status: 200) }
        self.init(link: link, cloud: opened.story.map(InCloud.story) ?? .book, account: account, shelf: shelf)
    }
}

extension Story {
    /// A story as the lobby tells of it: it has no picture, and no handle for the hero's face.
    init(_ told: Lobby.StoryInfo) {
        let played = (try? Date(told.lastPlayed, strategy: .iso8601)) ?? .distantPast
        self.init(
            id: told.id, title: told.title, hero: "", heroName: told.hero, place: told.place ?? "", drawing: nil, played: played,
            cloud: true)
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
