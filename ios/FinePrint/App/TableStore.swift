import ArtCache
import Relay
import Screen
import Seat
import SwiftUI
import TableLink
import TableUI

/// One table (picture-book system design §4.2): the seat's socket into one `Feed`, whose screen the
/// views draw, and the relay that carries the table's model calls. The socket runs while the app is in
/// front and closes when it leaves; the phone keeps no game on disk, so a table comes back from `seq` 0.
@MainActor @Observable
final class TableStore {
    /// One notice over the table, highest first (system design §5.3).
    enum Notice: Equatable {
        case version, replaced, signedOut, offline
    }

    let link: TableLink
    let art: ArtCache
    let carrier: Carrier
    let view: TableViewState
    private(set) var screen: Screen?
    private(set) var seatState: SeatClient.State = .connecting
    /// A known message that did not decode: the screen stopped there (spec R3).
    private(set) var fault: SeatClient.Fault?
    /// Either socket has been offline for more than 2 s: a quick reconnect shows nothing.
    private(set) var offlineLong = false
    private let seat: SeatClient
    private let feed = Feed()
    private var listening: Task<Void, Never>?
    private var offlineWait: Task<Void, Never>?

    init(link: TableLink, account: Account) {
        self.link = link
        art = ArtCache(token: link.seatToken, address: { link.artURL($0) })
        carrier = Carrier(link: link, account: account)
        view = TableViewState()
        let feed = feed
        seat = SeatClient(url: link.seatURL, lastSeq: { await feed.lastSeq })
        listening = Task { [weak self, seat] in
            for await output in seat.output { await self?.take(output) }
        }
    }

    var notice: Notice? {
        if fault != nil || screen?.view.refused != nil || carrier.state == .refused { return .version }
        if seatState == .replaced || carrier.state == .replaced { return .replaced }
        if carrier.carries, carrier.state == .signedOut { return .signedOut }
        return offlineLong ? .offline : nil
    }

    /// In front, the seat's socket and the relay run; in the background both let go (system design §5.2).
    func phase(_ phase: ScenePhase) {
        carrier.phase(phase)
        switch phase {
        case .active: Task { await seat.start() }
        case .background: Task { await seat.stop() }
        default: break
        }
    }

    /// The player's answer: the dock closes at once, then the intent goes to the open ask.
    func answer(_ intent: Intent) {
        Task {
            show(await feed.apply([.answered]))
            await seat.send(intent)
        }
    }

    /// The stage has shown the player's own roll.
    func settle() {
        Task { show(await feed.apply([.settle])) }
    }

    /// The player left: both sockets close and stay closed.
    func stop() {
        listening?.cancel()
        offlineWait?.cancel()
        carrier.stop()
        Task { await seat.stop() }
    }

    private func take(_ output: SeatClient.Output) async {
        switch output {
        case .message(let message):
            show(await feed.apply([.message(message)]))
        case .fault(let fault):
            await feed.stop(fault.why)
            self.fault = fault
        case .state(let state):
            seatState = state
            if state == .replaced { show(await feed.apply([.replaced(Words.current.otherPhone)])) }
            watchOffline()
        }
    }

    private func show(_ screen: Screen?) {
        guard let screen else { return }
        if self.screen == nil, let run = screen.view.hello?.hello.run { view.mapSeen = MapSeen.contains(run) }
        self.screen = screen
        if view.mapSeen, let run = screen.view.hello?.hello.run { MapSeen.add(run) }
    }

    private func watchOffline() {
        offlineWait?.cancel()
        let offline = seatState == .offline || carrier.state == .offline
        guard offline else {
            offlineLong = false
            return
        }
        offlineWait = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            offlineLong = true
        }
    }

    /// The carrier's state changed: the offline notice follows both sockets.
    func relayChanged() {
        watchOffline()
    }
}

/// The runs whose map the player has opened (spec F3): the last 10, in `UserDefaults`.
enum MapSeen {
    private static let key = "map-seen"

    static func contains(_ run: String) -> Bool {
        UserDefaults.standard.stringArray(forKey: key)?.contains(run) == true
    }

    static func add(_ run: String) {
        var runs = UserDefaults.standard.stringArray(forKey: key) ?? []
        guard !runs.contains(run) else { return }
        runs.append(run)
        UserDefaults.standard.set(Array(runs.suffix(10)), forKey: key)
    }
}
