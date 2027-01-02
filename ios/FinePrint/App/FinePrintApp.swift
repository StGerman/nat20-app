import Cloud
import SwiftUI
import TableLink
import TableUI

@main
struct FinePrintApp: App {
    @State private var flow = AppFlow()
    @State private var sheet: Sheet?
    @AppStorage(Preferences.appearance) private var appearance = Preferences.Appearance.phone
    private let words = Words.current

    init() {
        // A UI test talks to this machine only.
        if !Hooks.testing { NameServers.start() }
    }

    /// What opens over any screen (system design §4.4).
    enum Sheet: String, Identifiable {
        case settings, developer
        var id: String { rawValue }
    }

    var body: some Scene {
        WindowGroup {
            root
                .overlay(alignment: .topLeading) { PlayedMark() }
                .preferredColorScheme(appearance.scheme)
                .tint(Theme.accent)
                .onOpenURL { flow.open($0) }
                .sheet(item: $sheet) { sheet in
                    switch sheet {
                    case .settings:
                        SettingsSheet(account: flow.account, signOut: flow.signOut, deleteAccount: flow.deleteAccount) {
                            self.sheet = .developer
                        }
                    case .developer:
                        DeveloperScreen { text in
                            guard let link = TableLink(text) else { return false }
                            flow.sit(at: link)
                            return true
                        }
                        .presentationDetents([.medium, .large])
                    }
                }
                .alert(
                    words.tableAt, isPresented: Binding(get: { flow.asking }, set: { if !$0 { flow.offered = nil } }),
                    presenting: flow.offered, actions: offeredActions, message: { _ in Text(words.linkFromOutside) })
        }
    }

    /// "Sit at this table?" for a link opened from another app (A2): yes leaves any other table.
    @ViewBuilder private func offeredActions(_ link: TableLink) -> some View {
        Button(words.sitDown) { flow.sit(at: link) }
        Button(words.cancel, role: .cancel) { flow.offered = nil }
    }

    @ViewBuilder private var root: some View {
        switch flow.place {
        // Signed in and starting: the title page, its hairline drawing, nothing to press yet.
        case .starting: TitlePage(name: words.appName, line: "", busy: true) { EmptyView() }
        case .signedOut: SignInScreen(account: flow.account)
        case .link where flow.page != nil || flow.chooser != nil: StoriesScreen(flow: flow) { sheet = .settings }
        case .link: LinkScreen(lastTable: flow.shelf.lastTable, sit: flow.sit(at:), settings: { sheet = .settings })
        case .table(let store):
            // A new link is a new table: a new screen, with its own sockets.
            TableScreen(
                store: store, account: flow.account, leave: flow.leave, newStory: flow.newStory, goOn: flow.goOn,
                comeBack: { await flow.comeBack(to: store) }, settings: { sheet = .settings }
            )
            .id(ObjectIdentifier(store))
            .modifier(OnItsWay(back: flow.back))
        }
    }
}
