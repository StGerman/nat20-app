#if os(macOS)
    import AppKit
    import Foundation
    import Launcher
    import Observation

    /// What the menu's window draws (design §3) and the presses it sends the launcher (§4).
    @MainActor @Observable
    public final class MenuModel {
        public let launcher: Launcher
        public private(set) var state: LauncherState = .idle
        public private(set) var checkout: CheckoutState?
        public private(set) var choices = Choices()
        /// Whether the lists came from a running server, not the ones kept.
        public private(set) var fresh = false
        public private(set) var faces: [String: CGImage] = [:]
        /// The figure of the hero at the open table's human seat, for the middle of its code.
        public private(set) var doodle: CGImage?
        public private(set) var askedByClaude = false
        /// The first run's facts, once looked at; nil until then.
        public private(set) var preflight: (checkout: Bool, cargo: Bool)?
        /// The question the window asks before a press goes on (design §3.5, §3.7).
        public var question: Question?
        /// The hero chosen in the row of faces; nil is the pack's own (design §3.2).
        public var hero: String? {
            didSet { UserDefaults.standard.set(hero, forKey: "hero") }
        }
        /// The table's language (nat20-table CON-82): the book's, and a live game's Narrator, AI
        /// players and seat.
        public var language: Admin.Language = UserDefaults.standard.string(forKey: "language") == "ru" ? .ru : .en {
            didSet { UserDefaults.standard.set(language == .ru ? "ru" : "en", forKey: "language") }
        }
        public var showsSettings = false
        /// "Show the code" once a phone sits (design §3.5).
        public var showsCode = false
        /// The adventure opened last from the menu, for "Play … as" (design §3.6).
        public private(set) var lastAdventure: String?
        /// Settings, "Tools for Claude" (design §5.1): the listener on `127.0.0.1:7421`, on by default.
        public var toolsOn: Bool = true {
            didSet {
                UserDefaults.standard.set(toolsOn, forKey: "toolsOn")
                if toolsOn { startTools() } else { stopTools() }
            }
        }
        /// Why the tools are not listening, in words; nil when they are, or are off.
        public internal(set) var toolsRefusal: String?
        /// Why the checkout did not move, in words, for Settings.
        public private(set) var checkoutRefusal: String?
        /// The checkout's folder, for Settings.
        public private(set) var folder = ""
        var tools: ToolListener?
        var toolsToken = ""
        private var fetched: Date?
        private var polling: Task<Void, Never>?
        private let awake = Awake()
        /// What the press that was refused had already been allowed: the next answer adds to it.
        private var granted = Consent()
        /// The launcher's count of the menu's tables when last shown: a question's consent names it.
        private var generation = 0
        /// Why "Stop the table" did not stop it, in words; nil after a stop that worked.
        public private(set) var stopRefusal: String?

        public init(launcher: Launcher) {
            self.launcher = launcher
            hero = UserDefaults.standard.string(forKey: "hero")
            toolsOn = UserDefaults.standard.object(forKey: "toolsOn") as? Bool ?? true
            Task { await self.listen() }
            loadToken()
            if toolsOn { startTools() }
        }

        private func listen() async {
            await launcher.watch { [weak self] seen in
                Task { @MainActor in await self?.show(seen) }
            }
        }

        private func show(_ seen: LauncherSnapshot) async {
            let new = seen.state
            let moved = Self.tableID(new) != Self.tableID(state)
            if moved { (showsCode, stopRefusal, doodle) = (false, nil, nil) }
            (state, generation, askedByClaude) = (new, seen.generation, seen.askedByClaude)
            // The Mac stays awake while the menu's game waits or plays (rule 5), also behind an opening or
            // a failure that kept it; not once it ended.
            if seen.gameGoesOn { awake.hold() } else { awake.release() }
            guard case .open(let opened) = new else { return }
            keepLooking()
            if moved, let drawn = await launcher.seatedDoodle(), generation == seen.generation { doodle = QRCode.picture(drawn) }
            if let saved = opened.table.hero, !choices.heroes.contains(where: { $0.id == saved }) { await lookAtChoices() }
        }

        private static func tableID(_ state: LauncherState) -> String? {
            if case .open(let opened) = state { return opened.table.id }
            return nil
        }

        /// The window opened: look at everything once, then every two seconds while it is open (rule 7).
        public func opened() {
            keepLooking()
            Task {
                preflight = await launcher.preflight()
                folder = await launcher.checkoutFolder.path
                let fetch = fetched.map { Date().timeIntervalSince($0) > 60 } ?? true
                if fetch { fetched = Date() }
                checkout = await launcher.lookAtCheckout(fetch: fetch)
                await lookAtChoices()
            }
        }

        public func closed() {
            if case .open = state { return }
            polling?.cancel()
            polling = nil
        }

        private func keepLooking() {
            guard polling == nil else { return }
            polling = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(2))
                    guard let self else { return }
                    _ = await self.launcher.refresh()
                }
            }
        }

        public func lookAtChoices() async {
            let (listed, fresh) = await launcher.choices()
            (choices, self.fresh) = (listed, fresh)
            if let hero, !listed.heroes.contains(where: { $0.id == hero }), fresh { self.hero = nil }
            for id in faceIDs where faces[id] == nil {
                if let data = await launcher.face(id), let image = QRCode.picture(data) { faces[id] = image }
            }
        }

        private var faceIDs: [String] {
            let pack = choices.adventures.compactMap(\.hero)
            return Array(Set(pack + choices.heroes.filter(\.face).map(\.id)))
        }

        /// A line of the list (design §3.2): with a table open whose game has not ended, asks first.
        public func press(_ choice: Choice) {
            if case .open(let now) = state, now.table.state != .ended {
                (granted, question) = (Consent(generation: generation), .replace(title: now.table.title, choice: choice))
                return
            }
            run(choice)
        }

        /// The adventure's line, with the hero chosen in the row.
        public func play(_ adventure: Admin.AdventureInfo) {
            press(.adventure(adventure.id, hero: hero == adventure.hero ? nil : hero, language: language))
        }

        /// "Play … as" after the book closed (design §3.6).
        public func play(as hero: String) {
            let id = lastAdventure ?? choices.adventures.first?.id ?? "the_silent_mill"
            self.hero = hero
            run(.adventure(id, hero: hero, language: language))
        }

        public func answer(_ yes: Bool) {
            guard let asked = question else { return }
            question = nil
            if case .quit = asked {
                Task {
                    if yes { await launcher.quit() }
                    NSApplication.shared.terminate(nil)
                }
                return
            }
            guard yes else { return }
            switch asked {
            case .replace(_, let choice):
                run(choice, consent: Consent(stopGame: true, stopOutsideServer: granted.stopOutsideServer, generation: granted.generation))
            case .stopGame: Task { await stopAsking(Consent(stopGame: true, generation: granted.generation)) }
            case .outsideServer(let choice):
                run(choice, consent: Consent(stopGame: granted.stopGame, stopOutsideServer: true, generation: granted.generation))
            case .move(let folder, _): moveCheckout(to: folder, consent: Consent(stopOutsideServer: true))
            case .quit: break
            }
        }

        public func run(_ choice: Choice, consent: Consent = Consent()) {
            if case .adventure(let id, _, _) = choice { lastAdventure = id }
            Task {
                do {
                    try await launcher.open(choice, consent: consent)
                } catch LauncherFailure.outsideServer, LauncherFailure.otherTables {
                    (granted, question) = (consent, .outsideServer(choice))
                } catch LauncherFailure.inPlay(let title, let refused) {
                    (granted, question) = (
                        Consent(stopOutsideServer: consent.stopOutsideServer, generation: refused), .replace(title: title, choice: choice)
                    )
                } catch {
                    // The launcher's state says what failed.
                }
                await lookAtChoices()
            }
        }

        public func stop() {
            guard case .open(let now) = state else { return }
            if now.table.state == .playing {
                (granted, question) = (Consent(generation: generation), .stopGame(title: now.table.title))
                return
            }
            Task { await stopAsking() }
        }

        /// A phone may have sat since the last look, or Claude put another table in its place: the
        /// launcher's refusal asks the question then. Any other refusal shows on the table's screen,
        /// which keeps the table for another try.
        private func stopAsking(_ consent: Consent = Consent()) async {
            do {
                try await launcher.stop(consent: consent)
                stopRefusal = nil
            } catch LauncherFailure.inPlay(let title, let refused) {
                (granted, question) = (Consent(generation: refused), .stopGame(title: title))
            } catch {
                stopRefusal = "The table did not stop: \((error as? LauncherFailure)?.words ?? "\(error)")"
            }
        }

        public func cancel() {
            Task { await launcher.cancel() }
        }

        /// "Another table" after a game ended, and the failed screen's way back: the list again, or the
        /// menu's table if a failed replacement left it running.
        public func backToList() {
            Task {
                if case .failed = state {
                    await launcher.dismiss()
                } else {
                    await stopAsking()
                }
            }
        }

        public func switchToMain() {
            Task {
                try? await launcher.switchToMain()
                checkout = await launcher.lookAtCheckout(fetch: false)
            }
        }

        /// Settings, "Choose the checkout": kept for the next launch only once the launcher took it; asked
        /// first when its server holds tables (rule 4).
        public func moveCheckout(to folder: URL, consent: Consent = Consent()) {
            Task {
                do {
                    try await launcher.moveCheckout(to: folder, consent: consent)
                    UserDefaults.standard.set(folder.path, forKey: "checkout")
                    (self.folder, checkoutRefusal) = (folder.path, nil)
                } catch LauncherFailure.otherTables(let held) {
                    question = .move(folder: folder, words: LauncherFailure.held(held, then: "move the checkout"))
                } catch LauncherFailure.unreachable {
                    question = .move(folder: folder, words: Self.unread(then: "move the checkout"))
                } catch {
                    checkoutRefusal = "The checkout did not move: \((error as? LauncherFailure)?.words ?? "\(error)")"
                }
                preflight = await launcher.preflight()
                checkout = await launcher.lookAtCheckout(fetch: false)
            }
        }

        /// Quit, and stop the table (design §3.8): the server this menu started, never one it found; asked
        /// first when it holds tables the menu did not open (rule 4).
        public func quit() {
            Task {
                do {
                    let others = try await launcher.othersOnQuit()
                    if !others.isEmpty {
                        question = .quit(words: LauncherFailure.others(others, then: "quit"))
                        return
                    }
                } catch {
                    question = .quit(words: Self.unread(then: "quit"))
                    return
                }
                await launcher.quit()
                NSApplication.shared.terminate(nil)
            }
        }
    }

    extension MenuModel {
        /// The words when the menu's own server runs but its tables cannot be read.
        static func unread(then: String) -> String {
            "The table server does not answer, so the menu cannot see which tables it holds. Stop it anyway and \(then)?"
        }
    }

    /// What the window asks before it goes on.
    public enum Question: Equatable, Sendable {
        /// "Stop The arrivals book and open The Silent Mill?"
        case replace(title: String, choice: Choice)
        /// "Stop the game?"
        case stopGame(title: String)
        /// A server the menu did not start, or its own holding other tables, must go for the new build (rule 4).
        case outsideServer(Choice)
        /// Quit would end tables the menu did not open on its own server (rule 4).
        case quit(words: String)
        /// Moving the checkout stops the menu's server and every table it holds (rule 4).
        case move(folder: URL, words: String)
    }
#endif
