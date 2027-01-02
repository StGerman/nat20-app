import ArtCache
import PhoneLine
import Relay
import Screen
import Seat
import Stories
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
        /// Offline at a table that is open on the home network only.
        case offHome
    }

    /// What a table in the cloud holds: a story, by the lobby's id, or the arrivals book.
    enum InCloud: Equatable {
        case story(Story.ID)
        case book
    }

    let link: TableLink
    /// Nil for a table on a Mac.
    let cloud: InCloud?
    let art: ArtCache
    let carrier: Carrier
    let view: TableViewState
    private(set) var screen: Screen?
    /// The newest screen, while the one before it is being drawn.
    private var coming: Screen?
    private var drawing: Task<Void, Never>?
    private(set) var seatState: SeatClient.State = .connecting
    /// A known message that did not decode: the screen stopped there (spec R3).
    private(set) var fault: SeatClient.Fault?
    /// Either socket has been offline for more than 2 s: a quick reconnect shows nothing.
    private(set) var offlineLong = false
    /// The seat dropped and has not been back online since: its retries keep it down.
    private var seatDown = false
    private let seat: SeatClient
    /// The way to a table reached from any network; nil for one on the home network only.
    private let line: PhoneLine?
    private var times = LineTimes()
    private let feed = Feed()
    private var listening: Task<Void, Never>?
    private var hearingLeft: Task<Void, Never>?
    private var offlineWait: Task<Void, Never>?
    /// Every start and stop of the seat, one after the other: separate tasks could reach it out of order.
    private var lifecycle: Task<Void, Never>?
    /// The game ended and another adventure follows (CON-156): its run answers the next connect, so the seat is
    /// not started again here, and the table that is closed meanwhile is no outage.
    private var rests = false
    /// The player left: nothing starts the sockets again.
    private var stopped = false
    /// Hears every screen shown, and writes the story down.
    private let shelf: Shelf

    init(link: TableLink, cloud: InCloud? = nil, account: Account, shelf: Shelf) {
        (self.link, self.cloud, self.shelf) = (link, cloud, shelf)
        let (leaving, leave) = AsyncStream<PhoneLine.Left>.makeStream()
        let line = PhoneLine(link: link, onLeft: { leave.yield($0) })
        self.line = line
        art = ArtCache(token: link.seatToken, address: { link.artURL($0) }, carry: Hooks.art ?? line.map(Self.carry))
        carrier = Carrier(link: link, line: line, account: account)
        view = TableViewState()
        let feed = feed
        seat = SeatClient(
            url: link.seatURL, lastSeq: { await feed.lastSeq },
            choices: { [Preferences.minds, Preferences.voiceChoice] },
            connect: { url in line?.seat() ?? WebSocketConnection(url) })
        hearingLeft = Task { [weak self] in
            for await why in leaving { self?.carrier.left(why) }
        }
        listening = Task { [weak self, seat] in
            for await output in seat.output { await self?.take(output) }
        }
    }

    /// The table's pictures over the line, as the cache asks for them.
    private static func carry(_ line: PhoneLine) -> ArtCache.Carry {
        return { path, etag in
            let asked = ContinuousClock.now
            let picture = await line.picture(path, etag: etag)
            LineTimes.picture(picture.data.count, ContinuousClock.now - asked)
            return ArtCache.Answer(status: picture.status, etag: picture.etag, data: picture.data)
        }
    }

    /// The app's own lines over this table, in the table's language.
    var words: Words { .at(screen?.chrome.language) }

    var notice: Notice? {
        if fault != nil || screen?.view.refused != nil || carrier.state == .refused { return .version }
        if seatState == .replaced || carrier.state == .replaced { return .replaced }
        if carrier.carries, carrier.state == .signedOut { return .signedOut }
        guard offlineLong else { return nil }
        return line == nil && cloud == nil ? .offHome : .offline
    }

    /// In front, the seat's socket and the relay run; in the background both let go (system design §5.2).
    /// Another phone took the seat, or the player left: coming back to the front starts nothing, but
    /// going to the background always lets go of what is still open.
    func phase(_ phase: ScenePhase) {
        guard !stopped else { return }
        switch phase {
        case .active:
            if seatState != .replaced { times.front() }
            line?.start()
            if carrier.state != .replaced { carrier.phase(phase) }
            if seatState != .replaced, !rests { chain { seat in await seat.start() } }
        case .background:
            times.rest()
            carrier.phase(phase)
            chain { seat in await seat.stop() }
        default: break
        }
    }

    private func chain(_ step: @escaping @Sendable (SeatClient) async -> Void) {
        let previous = lifecycle
        lifecycle = Task { [seat] in
            await previous?.value
            await step(seat)
        }
    }

    /// The player's answer: the dock closes at once, then the intent goes to the open ask. With the seat
    /// offline nothing is sent, and typed words go back into the field.
    func answer(_ intent: Wire.PlayerIntent) {
        // Under any notice (a stopped screen, another phone, signed out, no connection) nothing is sent.
        guard seatState == .online, notice == nil else {
            view.draft.comeBack()
            return
        }
        let suggestions = screen.flatMap(view.met)
        Task {
            show(await feed.apply([.answered]))
            await seat.send(intent, suggestions: suggestions)
        }
    }

    /// The player chose otherwise in Settings: the Narrator takes another voice up at its next call, and the
    /// agents think as asked from the next scene on.
    func choose(_ choice: Wire.PageMessage) {
        Task { await seat.choose(choice) }
    }

    /// The stage has shown the player's own roll; a roll that no longer stands there settles nothing.
    func settle(_ id: String) {
        Task { show(await feed.settle(id)) }
    }

    /// The player goes into the fight that opened: what the table sent since is shown (decision 42).
    func enterFight() {
        Task { show(await feed.enterFight()) }
    }

    /// The map was opened: kept for this run at once, not only with the next screen (spec F3).
    func mapOpened() {
        guard view.mapSeen, let run = screen?.view.hello?.hello.run else { return }
        MapSeen.add(run)
    }

    /// The player left: both sockets close and stay closed.
    func stop() {
        stopped = true
        shelf.letGo(of: art)
        listening?.cancel()
        hearingLeft?.cancel()
        drawing?.cancel()
        offlineWait?.cancel()
        carrier.stop()
        chain { seat in await seat.stop() }
    }

    private func take(_ output: SeatClient.Output) async {
        switch output {
        case .message(let message):
            view.heard(message)
            if let end = message.end {
                // In the cloud the table's Machine goes when its game ends, for whatever reason.
                rests = end.then != nil || cloud != nil
                watchOffline()
            }
            show(await feed.apply([.message(message)]))
        case .fault(let fault):
            await feed.stop(fault.why)
            self.fault = fault
        case .state(let state):
            seatState = state
            if state == .online {
                seatDown = false
                times.online()
            }
            if state == .offline {
                seatDown = true
                times.dropped()
                if let why = line?.trouble { LineTimes.trouble(why) }
            }
            if state == .replaced { show(await feed.apply([.replaced(words.otherPhone)])) }
            watchOffline()
        }
    }

    /// One screen a frame, the newest: of several in one frame the views hear only the first change, and
    /// the pen would never learn of the last lines.
    private func show(_ screen: Screen?) {
        guard let screen, !stopped else { return }
        coming = screen
        guard drawing == nil else { return }
        drawing = Task {
            while !Task.isCancelled, let next = coming {
                coming = nil
                put(next)
                try? await Task.sleep(for: .milliseconds(20))
            }
            // A frame that took longer than that drops the last change all the same, and no other may follow.
            if !Task.isCancelled, let screen = self.screen { view.hear(screen) }
            drawing = nil
        }
    }

    private func put(_ screen: Screen) {
        if self.screen == nil, let run = screen.view.hello?.hello.run { view.mapSeen = MapSeen.contains(run) }
        self.screen = screen
        if view.mapSeen, let run = screen.view.hello?.hello.run { MapSeen.add(run) }
        switch cloud {
        case .story(let id): shelf.tell(screen, from: link, cloud: id, art: art)
        case .book: break
        case nil: shelf.tell(screen, from: link, art: art)
        }
    }

    /// One outage, one timer: retries in between keep it running, and only a socket back online ends it.
    private func watchOffline() {
        guard !rests, seatDown || carrier.state == .offline else {
            offlineWait?.cancel()
            offlineWait = nil
            offlineLong = false
            return
        }
        guard offlineWait == nil, !offlineLong else { return }
        offlineWait = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            offlineLong = true
            offlineWait = nil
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
