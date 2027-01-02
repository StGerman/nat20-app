import Seat
import SwiftUI
import TableUI
import UIKit

/// The table: the native frame over the store's screen (spec §5.6), the notices over it (F7), and what
/// the hand feels at the big moments (design decision 59).
struct TableScreen: View {
    let store: TableStore
    let account: Account
    let leave: () -> Void
    let newStory: () -> Void
    let goOn: () -> Void
    /// A table in the cloud does not answer: it is asked for again.
    let comeBack: @MainActor () async -> Void
    let settings: () -> Void
    @AppStorage(Preferences.voice) private var voice = Wire.NarratorVoice.plain
    @AppStorage(Preferences.narratorModel) private var narratorModel: String?
    @AppStorage(Preferences.playersEffort) private var playersEffort: Wire.PlayersEffort?
    @AppStorage(Preferences.textSpeed) private var speed = TextSpeed.usual
    @AppStorage(Preferences.animationSpeed) private var animationSpeed = AnimationSpeed.usual
    @AppStorage(Preferences.lightEndTurn) private var lightEndTurn = true
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack(alignment: .top) {
            if let screen = store.screen, let book = screen.book {
                // The arrivals book is its own page (CON-88): no bar of four, no story.
                BookPage(book: book, state: store.view, language: screen.chrome.language, art: store.art, actions: actions)
                    // His questions count as the table's do, so the turn's vibration comes for them too.
                    .onChange(of: screen.view.ask?.id, initial: true) { _, _ in store.view.asked(screen) }
            } else if let screen = store.screen {
                TableFrame(screen: screen, state: store.view, art: store.art, actions: actions)
            } else {
                Theme.ground.ignoresSafeArea()
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .safeAreaInset(edge: .top) { leaveOnly }
            }
            NoticeView(notice: store.notice, account: account, words: store.words, cloud: store.cloud)
                .padding(.horizontal, 16)
                .padding(.top, 64)
        }
        .environment(\.animationSpeed, animationSpeed)
        .environment(\.lightsEndTurn, lightEndTurn)
        .environment(\.momentsHold, Hooks.momentsHold)
        // At the table the phone does not lock by itself: a locked phone makes the table wait.
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            store.phase(.active)
            store.view.sounds = .phone
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            Sounds.phone.fadeTune()
        }
        .onChange(of: store.view.felt) { _, felt in
            if let what = felt.what { Hand.phone.feel(what) }
        }
        .onChange(of: store.screen?.view.stage) { _, roll in
            if roll != nil { Hand.phone.awaitDie() }
        }
        .onChange(of: phase) { _, now in store.phase(now) }
        .onChange(of: store.carrier.state) { _, now in
            store.relayChanged()
            // The phone found itself signed out (a refused refresh): the account says so too.
            if now == .signedOut { Task { await account.check() } }
        }
        .onChange(of: account.status) { _, now in
            if now == .signedIn { store.carrier.signedIn() }
            // Signed out in Settings mid-game: the relay stops its calls and the table hears it now.
            if now == .signedOut { store.carrier.signedOut() }
        }
        .task(id: store.offlineLong && phase == .active) {
            guard store.offlineLong, phase == .active else { return }
            await comeBack()
        }
        .onChange(of: voice) { _, _ in store.choose(Preferences.voiceChoice) }
        .onChange(of: [narratorModel, playersEffort?.rawValue]) { _, _ in store.choose(Preferences.minds) }
        .onChange(of: speed, initial: true) { _, now in store.view.speed = now }
        .onChange(of: store.view.mapSeen) { _, _ in store.mapOpened() }
    }

    private var actions: TableActions {
        var actions = TableActions(
            send: store.answer, leave: leave, settings: settings, settle: store.settle, enterFight: store.enterFight)
        (actions.newStory, actions.goOn) = (newStory, goOn)
        return actions
    }

    /// Before the first screen: leave is already there.
    private var leaveOnly: some View {
        HStack {
            Button(action: leave) {
                Image(systemName: "chevron.backward").font(.body.weight(.semibold)).frame(width: 44, height: 44)
            }
            .glassButton(in: Circle())
            .accessibilityLabel(store.words.leave)
            .accessibilityIdentifier("table.leave")
            Spacer()
        }
        .padding(.horizontal, 12)
    }
}

/// One notice over the table; the screen beneath stays readable and still (spec F7).
struct NoticeView: View {
    let notice: TableStore.Notice?
    let account: Account
    let words: Words
    let cloud: TableStore.InCloud?

    var body: some View {
        if let notice {
            VStack(spacing: 8) {
                Text(line(notice)).font(.callout).multilineTextAlignment(.center)
                if notice == .signedOut, account.status != .signingIn {
                    Button(words.signIn) { account.signIn() }.buttonStyle(.borderedProminent).tint(Theme.ink)
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(12)
            .frame(maxWidth: .infinity)
            .tableGlass(in: RoundedRectangle(cornerRadius: 18))
            .accessibilityIdentifier("notice")
        }
    }

    private func line(_ notice: TableStore.Notice) -> String {
        switch notice {
        case .version: cloud != nil ? words.cloud.oldApp : words.oldApp
        case .replaced: words.otherPhone
        case .signedOut: words.phoneSignedOut
        case .offline:
            switch cloud {
            case .story: words.cloud.offline
            case .book: words.cloud.offlineAtBook
            case nil: words.noTable
            }
        case .offHome: words.noHomeTable
        }
    }
}
