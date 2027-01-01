# The native table: how it is built

- **Status:** Proposed, 2026-12-04, for Stas's review. No task rows until he accepts it.
- **What it is:** the engineering half of the native picture book: modules, state and data flow, persistence, reconnect and background, the golden pipeline, lint, and how the WebView and the old shell leave (the WebView in PR 4, after Stas plays CON-37 on it: his card, 2026-12-04). It decides nothing about looks or behaviour.
- **Reads with:** the design, nat20-app #13 (`docs/picture-book-design.md`: screens, looks, and Stas's decisions of 2026-12-04), and the product spec, nat20-app #14 (`docs/picture-book-spec.md`: behaviour and acceptance). Where this file touches a screen, those win. The 4a design (`docs/system-design.md`) still holds for the relay and the sign-in, which this file leaves as they are.
- **Fixed inputs (Stas, 2026-12-04):** the phone makes the screen, with the page's reducer ported to Swift as a pure `Screen` module; the seat wire stays v1; the page's reducer in nat20-table is the oracle for the port through golden screens, and after the port **Swift goes first and the page is frozen** (Stas's card, 2026-12-04, §6.3); variant 4a only, 4b not in scope; no pause anywhere; dock C "Moves first"; the QR link; developer mode.

## 1. Summary

Three new modules join `TableKit`, and the app's wiring gets one store:

```
          Mac: table server (nat20-table)                      iPhone: Fine Print (nat20-app)
 ┌──────────────────────────────────────────┐      ┌───────────────────────────────────────────────────┐
 │ WebSeat ── ws /?token=<seat> (seat v1) ──┼──────┼─► Seat: SeatClient (actor) ─► Wire.HostMessage    │
 │ GET /art/… (seat token in a header) ─────┼──────┼─► ArtCache                         │              │
 │ RelayHub ── ws /relay (relay wire) ──────┼──────┼─► Relay: Carrier (as today)        ▼              │
 │                                          │      │   TableStore (@MainActor) ─► Feed (actor)         │
 │ page reducer, frozen + golden script ────┼─ CI ─┼─►   reduce(Screen, Action) -> Screen  (Screen)    │
 └──────────────────────────────────────────┘      │                                    │              │
                                                   │   TableUI: views of Screen + ViewState ◄┘          │
                                                   └───────────────────────────────────────────────────┘
```

- **One way in for the game:** the seat socket. **One way to change the screen:** `reduce`. **One way out:** an `intent` through the store.
- **The table is the only memory of the game.** The phone keeps no game state on disk, only the list of its stories: name, hero, place and drawings (spec §5.3a); after a kill it resumes from `seq` 0 and builds the screen again.
- **The page's reducer is the oracle for the port, then frozen.** Everything the page draws today is ported and must match its goldens. Every new screen feature after that is written in Swift first, and only there; the page gets none (§6.3).

## 2. Requirements this design is held to

| # | Requirement | Target | Checked by |
|---|---|---|---|
| N1 | Same screen as the page on everything the page draws, from the same tape | 0 differences on the golden's keys at every checkpoint | golden test, SwiftPM |
| N2 | `Screen` is deterministic | no clock, random number, I/O or UI import in `Sources/Screen` | SwiftLint custom rules (§8) |
| N3 | A live message costs little | `reduce` under 2 ms per message for a 1,000-line story | a SwiftPM benchmark on the Mac, reported not gated; on the phone, the Developer screen's timing |
| N4 | A rebuild after a kill is quick | 2,000 messages to a screen in under 500 ms on the phone, off the main thread | the same benchmark, and the Developer screen's last rebuild time |
| N5 | Nothing the table did not send this seat | no source of game data but the seat socket and `/art` | design review; Rule 3 tests stay in nat20-table |
| N6 | Swift 6, strict concurrency, zero warnings | as `ci/test.sh` already enforces | CI |
| N7 | The limits of `docs/quality-gates.md` | 300-line files, 40-line functions, 5 parameters | `swift-lint` |

## 3. Modules

```
Packages/TableKit/Sources/
  SignIn/      unchanged
  Relay/       unchanged
  TableLink/   + seatURL, artURL; parses the QR's text the same way as a pasted or opened link
  Seat/        Wire.generated.swift (the table's seat wire types); TableEvent (the screen's view); SeatClient; Tape
  Screen/      Screen and its parts; Action; reduce; the ported rules; Words (generated, §6.2)
  TableUI/     views, theme tokens, Literata, the marks; ViewState; previews from goldens
  Scenery/     a place's model drawn with Metal; its shaders are compiled in CI (ci/build-shaders.sh)
  ArtCache/    fetch and cache of art by URL, seat token in a header
ios/FinePrint/App/
  AppFlow      signed out → link → table, the offered link, sheets (§4.4)
  TableStore   one per table: SeatClient + Feed + Carrier, the notices, the recorder
  Scanner      VisionKit's DataScannerViewController, wrapped; iOS only, so not in the package
  existing     Account, Carrier, Words (the app's own lines)
```

**Who imports whom.** Arrows point down only, and each is a target dependency in `Package.swift`:

| Module | May import | Never |
|---|---|---|
| `Seat` | Foundation, `TableLink` | SwiftUI, UIKit, `Screen` |
| `Screen` | `Seat` (types only), Foundation for `Codable` | SwiftUI, UIKit, `URLSession`, `Date()`, random, `SeatClient` |
| `ArtCache` | Foundation | `Screen` |
| `Scenery` | `Screen`, Metal; draws a place's model and knows nobody standing on it | `TableUI`, SwiftUI |
| `TableUI` | `Screen`, `ArtCache`, `Scenery`, SwiftUI, UIKit (the paragraph view, the map's scroll view) | `Seat`'s socket, `Relay`, `SignIn` |
| app target | everything | |

`TableUI` never sees the socket: a view gets a `Screen`, its `ViewState`, and closures for what the player does. The Mac target (CON-39) links the same four modules and brings its own app target.

**Size, so the limits fit.** The TypeScript to port is `page/reduce.ts` (618 lines), `page/chrome.ts` (267), `page/labels.ts` (108), the parts of `ui/people.ts` and `ui/lines.ts` the reducer calls (about 250), and the lens, label and sheet rules PR 1 moves out of `page/app.ts` (about 150). Expect 2,000 to 2,500 lines of Swift in about 12 files, one per concern, each under 300 lines: `Reduce`, `Shown` (events to rows), `Hold` (held lines, told deaths, releases), `Rolls` (tokens and `placed`), `Cards`, `Dock`, `Chrome`, `Lens`, `Labels`, `Sheet`, `People`, `Words`.

## 4. State and data flow

### 4.1 Types

- **Seat messages** are the table's own types, generated (CON-48, decision 0118): nat20-table's `cargo run -p xtask -- gen` writes `generated/Wire.generated.swift` from `crates/nat20-seat-contract`, and `ci/pull-goldens.sh` fetches it into `Seat/`. `Wire.HostMessage`, `Wire.TableEvent` (the engine's `Event` inside it included), `Wire.HumanPrompt`, `Wire.PlayerIntent` and `Wire.PageMessage` decode the whole wire; a known kind with a field missing or of another type is a fault, an unknown kind decodes as `.unknown` and is skipped. The `hello` hash pins every field, so an added field is a new wire, never one the app ignores. The reducer reads an event through `TableEvent`, which keeps the typed value and the same value as JSON. (Until CON-48 the app wrote these types by hand, decoding only the fields the reducer reads.)
- **Generated, not hand-written** (CON-48). Until then the seat wire was zod with loose event bodies and the app wrote its types by hand; since table #663 the contract crate types every body, and its schema feeds the Swift emitter in `xtask gen`.
- **`Screen`** is a tree of `struct`s, `Equatable`, `Codable`, `Sendable`. Its ported part is field for field the shapes the TypeScript side writes as goldens: `PageView` plus `Chrome`, the lens, the labels and the sheet (§6.1). Keys match the TypeScript names, so a golden compares as JSON. Fields added after the port (the opener, the map) are Swift's own and have no TypeScript twin. The grouping drawn in design §5 (`lines`, `top`, `me`, `dock`, `where`, `people`, `map`, `sheet`, `live`) is how `TableUI` reads it, through computed properties; it is not a second model.
- **`Action`** is `.message(Wire.HostMessage)`, `.answered`, `.settle`, `.replaced(String)`: the seat's messages and the page's own three actions (design §5).

### 4.2 The loop

```
SeatClient ──AsyncStream<SeatClient.Output>──► TableStore (@MainActor, @Observable)
  .message / .fault / .state                      │ .state  → notices (§5.3)
                                                  │ .message → Feed.apply([.message(m)])
                                                  ▼
                                    Feed (actor): screen, lastSeq, fault
                                      reduce each action in order; on a known kind that fails
                                      to decode or apply: stop, keep lastSeq, set fault
                                                  │ publishes Screen, coalesced to one per frame
                                                  ▼
                                    TableStore.screen ──► TableUI
TableUI ── tap / send ──► TableStore.answer(intent): Feed.apply([.answered]); SeatClient.send(intent)
```

- **Order.** One `SeatClient` per table, one stream, one `Feed`: messages are applied in the order they arrived, never in parallel. `Feed` is an actor so a replay of thousands of messages runs off the main thread (N4). Live messages take the same path; there is one path, not two.
- **Catching up.** `hello` carries the table's last event `seq` at connect (an optional field, added in table PR 1). Until `Feed` has applied that `seq`, it is catching up: it publishes nothing, so the old screen (or the empty one after a kill) stays, and it reports the mark to the store. When it reaches the mark it publishes once, and every roll id and map line in that screen is marked already played (§4.3). After that, `Feed` publishes the newest `Screen` at most once per display frame. A die therefore plays only for a roll that arrived after the mark, however many frames a replay takes.
- **Decode faults.** `SeatClient` decodes. An unknown event kind or host message type becomes `.unknown` and the reducer skips it. A known kind that fails to decode is passed on as `.fault(seq, kind, error)`; `Feed` stops there, keeps `lastSeq`, and the store shows the version notice (spec R3). Nothing after a fault is applied until the app is updated and the table is joined again.
- **`hello`.** The app is built with the table's `WIRE_VERSION` and `WIRE_HASH` (§6.2). A different pair makes the reducer's refused screen, as `reduce.ts` does with `Built`, and the store shows the version notice.

### 4.3 View state

What is about this screen and not about the game lives in `ViewState`, an `@Observable` the store owns, never in `Screen`: the page shown, the scroll anchor, the text typed and not sent, the roll ids the die has played, the map lines already drawn in, the open sheet. A rebuild from `seq` 0 marks every roll id and map line in the rebuilt screen as already played, so nothing animates twice. The typed text is lost on a kill, as spec F2 allows.

Two flags outlive a launch, per game: the map opened once (the Map dot and the legend's first look, design §7.4) and nothing else. They are kept in `UserDefaults` under the run id, the last 10 runs only.

### 4.4 Before the table

`AppFlow` is one enum on the main actor: `.signedOut(offered: TableLink?)`, `.link(offered: TableLink?)`, `.table(TableStore)`. Sign-in moves `.signedOut` to `.link`, and an offered link waiting there asks its question at once (spec A2). A scan sits the player at once (spec L2); a link from another app sets `offered`. Settings and Developer are sheets over any state. Developer mode is a `UserDefaults` flag that is on in a debug build by default; seven taps on Version set it in any build.

The scanner is `DataScannerViewController` (VisionKit) for QR codes only, in a `UIViewControllerRepresentable` in the app target. Each recognised payload goes through `TableLink(_:)`; nil is ignored without a word (spec L2). Camera permission is read from `AVCaptureDevice.authorizationStatus(for: .video)`; refused shows spec L4. `DataScannerViewController.isSupported` is false on the simulator, which is why pasting lives in Developer. UI tests inject a payload through a launch argument in debug builds only.

## 5. The socket, the background, and coming back

### 5.1 `SeatClient`

An actor around `URLSessionWebSocketTask`, opened at `ws://<host>:<port>/?token=<seat>`:

1. On open, read `hello` (its `seq` is the catch-up mark, §4.2), then send `resume {seq: lastSeq}`, where `lastSeq` comes from `Feed` (0 on a new store).
2. Read frames, decode, yield `.message` in order.
3. On a close or error: yield `.state(.offline)`, reconnect after 1, 2, 4, then every 5 s while the app is in front, and resume again from `Feed`'s `lastSeq`.
4. On close code 4001 (`CLOSE_REPLACED`): yield `.state(.replaced)` and stop; it is not retried (design §5).
5. `send(intent)` writes one `intent {id, intent}` for the open ask's id. A send that fails is not retried by the client: the table answers a lost intent by asking again after `resume`, and the reducer's `refused` path reopens the dock.

No `pause`, no `command` frames: the app sends `intent` and `resume` only (spec F5, F6).

### 5.2 Background and lock

| Moment | Seat socket | Relay (`Carrier`, unchanged) | Screen |
|---|---|---|---|
| Goes to the background | closed at once | asks iOS for time, drains the calls in hand, then closes (4a §5.3) | kept in memory |
| Comes back, process alive | reopened, `resume` from `lastSeq` | reconnects, `hello`, the table resends cut calls | updated from the missed messages |
| Comes back after iOS killed it | new store, `resume {seq: 0}` | as above | rebuilt off the main thread (N4) |
| Phone locked at the table | as background | as background: the table waits (CON-36) | nothing new is drawn; no pause state |

The seat socket is never kept alive in the background: nothing on it needs the phone, and the table keeps what `resume` needs.

**Resume must be lossless, and is not today.** `WebSeat`'s `resume` replays the numbered events and then only what stands now (busy, preview, answering, the open ask). It does not replay a past `unnarrated` or a past `ask`, and both release held lines in the reducer. So a screen rebuilt from `seq` 0 can attach an engine line that was released live to a later narration, and differ from the screen the player saw; the page has the same fault on a reload today. Table PR 1 fixes it before anything relies on a rebuild: `WebSeat` keeps those two in its replay log in the order they were sent and replays them in place, and a test with no model checks, on every tape, that the screen built live equals the screen rebuilt from `resume {seq: 0}` and from a `resume` cut at each checkpoint. `isIdleTimerDisabled` stays on at the table, as today.

### 5.3 Notices

The store derives one notice from the two clients and the account, highest first: the version notice (a refused `hello`, or a fault), another phone took the seat (`.replaced` on either socket), signed out (from `Carrier`), no connection (either socket offline for more than 2 s, so a quick reconnect shows nothing). The words are the existing lines of `Words.swift` (spec F7).

## 6. The golden pipeline

### 6.1 In nat20-table (PR 1, `table:`)

- **Tapes.** A tape is a `seat-wire.jsonl` as `WebSeat` writes it (`{seq, seat, event}` and `{seat, message}` lines), plus page action lines `{action: "answered" | "settle" | "replaced", text?}`. The app's recorder (Developer, PR 9) writes this format directly. For tapes cut from a run, the script inserts `answered` before each `said` event and `settle` after each own roll, which is when the page does them. The starting set: the four recorded fixtures in `game/test/fixtures/` (`green`, `yard`, `night-wolves-ru`, `the-way-back-ru`), the narrated fight of `page-wires.ts`, and the moments of design §12 as each lands.
- **Script.** `npm run screens:golden` replays each tape through `reduce`, `chromeOf`, and the pure module of lens, labels and sheet, and writes `contract/seat/goldens/<tape>.screens.jsonl` (`game/test/goldens/` before CON-56, table #725): one line per **checkpoint**, `{step, seq, screen}`. Checkpoints are every `ask`, every `unnarrated`, the end, and the cut points the tape names (the message before each narration that tells a held line, a death or a map line). Full screens at every step would grow with the square of the story; checkpoints keep a tape under about 2 MB.
- **Canonical JSON.** Keys sorted, `undefined` dropped, numbers as JSON writes them. Swift encodes with `.sortedKeys` and drops nil. The test compares both ways: every key the golden holds must be equal in Swift, and every key Swift writes must be in the golden, so a field Swift fails to clear (a `stage` left standing) fails. The only exceptions are the Swift-only fields of §6.3, named in one allowlist in `ScreenTests` that grows with each feature PR. On a mismatch the test prints the first differing JSON path.
- **Words.** The reducer reads the table's words (`SEAT_WORDS` to recognise a sheet, an overlay or a refusal; `UI_WORDS` for the dock and the lens). The script writes the subset it reads as `goldens/words.json`, and the wire's `WIRE_VERSION` and `WIRE_HASH` as `goldens/wire.json`. Swift never holds a hand-copied table word.
- **Check.** `npm run screens:check` regenerates and fails on any diff, in the `ts` CI job. With the page frozen, the goldens change only when a table PR changes something the page already shows (an existing event's body, a word the reducer reads); that PR commits them regenerated and says why.
- **The `DEPRECATED(CON-38)` marks on `chromeOf` and `game/test/page-chrome.test.ts` come off in this PR:** the golden script reads `chromeOf`, so it no longer goes with `shell/`.

### 6.2 In nat20-app (PR 3)

- `Packages/TableKit/Tests/ScreenTests/Goldens/` holds the tapes, the screens, `words.json`, `wire.json`, and `SOURCE` (the nat20-table commit and each file's sha256).
- `ci/pull-goldens.sh <table-commit>` fetches them with `gh api` and rewrites `SOURCE`. Moving to a new table commit is its own PR, `app: Goldens from table <sha>`, with whatever Swift change makes them pass.
- `words.json` becomes `Screen/Words.generated.swift` through a small script in the same PR, never by hand; `Seat/Wire.generated.swift` is the table's own generated file, fetched at the same commit. Tests check both against `wire.json` beside them, the relay's pair included.
- **The test:** `@Test(arguments: tapes)` replays a tape through `Feed`'s reducer and compares every checkpoint. A second test feeds every recorded message to the decoder: all decode, an unknown kind is skipped and the next still applies, a known kind with a broken body stops with `seq` unmoved (design §12, row 4).
- **Drift:** a weekly, non-gating job `goldens-drift` compares `SOURCE` with nat20-table `main`'s goldens and opens nothing; a red run means the table changed something the page shows, and the app has not caught up.

### 6.3 Swift first, the page frozen (Stas, 2026-12-04)

Once PR 3 matches the goldens, the Swift reducer leads.

- **The page is frozen.** `page/reduce.ts`, `page/chrome.ts` and the pure module of PR 1 take no new feature. A table PR may still fix them for the browser seat (`--seat web`), which keeps what it draws today and nothing more.
- **A new screen feature** (the opener of AGT-159, the seat's `map` of MAP-40) is two PRs, as any wire change is: a `table:` PR that sends the data and adds a tape that shows it (in `game/test/fixtures/`, which its own wire tests need anyway), then an `app:` PR that pulls the tape and builds the feature in `Screen` and `TableUI`.
- **Its check is Swift's alone.** `ScreenTests` asserts the new fields on that tape by name, including the telling-order cases (design §12: a map line and an opener appear only after the narration that tells them). There is no second copy to compare with; that is the price of writing each rule once.
- **Words.** Words the table already has keep coming from `words.json`. A word a new phone feature needs lives in the app beside `Words.swift`, in English and Russian, and goes to Vera like any line a player sees.

## 7. Art

- **Route** (table PR 1): `GET /art/<path>` with `Authorization: Bearer <seat token>`, served only if this seat's data has named the file (design §5). The token is in a header, not the URL, so a URL is the same across runs and caches.
- **The gate covers `/art` only** until the page's files stop being served: today the page's bundle serves every portrait with no token. It closes when PR 4 deletes the WebView and CON-38 stops a `--seat-lan` table serving the page's files (§9).
- **`ArtCache`:** a `URLSession` with its own `URLCache` (memory 32 MB, disk 300 MB) and the table's `ETag`. Images decode off the main thread and are downsampled to the size drawn (`CGImageSourceCreateThumbnailAtIndex`), since the plates are up to 8 MB on disk.
- **A failed load** never empties a frame: the view falls back as design §11 says. `ArtCache` retries once on the next appearance, not in a loop.
- **Bundled, not fetched:** Literata, the marks, the app icon, OpenAI's two marks (design §7.6).

## 8. Lint and tests

- **Limits** stay as `docs/quality-gates.md` has them. Two `custom_rules` in `.swiftlint.yml`, each `included` only under `Packages/TableKit/Sources/Screen/`:
  - `screen_pure_imports`: any `import` other than `Foundation` and `Seat` fails;
  - `screen_no_world`: `Date(`, `.now`, `random`, `UUID(`, `URLSession`, `DispatchQueue`, `Task {` fail.
  This is N2, held by the gate and not by review.
- **Package tests** (Swift Testing, `ci/test.sh`): `SeatTests` (decode every tape, `SeatClient` against a local WebSocket fake on `127.0.0.1`: resume, backoff, 4001), `ScreenTests` (goldens, decode faults, the benchmark of N3 and N4, reported in the job summary), `ArtCacheTests` (`URLProtocol` stub: header, cache hit, failure), `TableLinkTests` (+ the QR payload is the same link).
- **App UI tests** (XCUITest, their own target, the `ios-app` job on the simulator): the spec §6 rows marked "UI test on the simulator", with the scan injected and a recorded tape served by a local fake table. This is the one XCTest target, as quality-gates allows.
- **Previews:** every `TableUI` view has previews built from screens the reducer makes from recorded tapes, so a reviewer sees real states and not invented ones.
- **Not here:** image snapshot tests. The simulator tour pictures in each PR, light and dark, are the check (design §12); a snapshot library would be a new dependency for a team of one reviewer.

## 9. Migration and the old code

| Step | When | What leaves | Marker until then |
|---|---|---|---|
| 1 | Before PR 4 merges | nothing: Stas plays CON-37 (the 4a exit, Mill s1 and s3) on today's app, with the page in its WebView | none |
| 2 | PR 4, the native frame | in nat20-app: the WebView path of `TableScreen.swift`, `reloadIfGone`, `TableLink.pageURL` and the page insets; `ConnectScreen.swift` (replaced by Sign in and Table link); `ios/SignInSpike/` and `ios-siwc.yml` if still there (4a §5.6 owed it to PR 7) | none: deleted in the same PR, so there is no "Native table" switch |
| 3 | CON-38, after CON-37 | in nat20-table: `shell/`, `shell.yml`, `shell=native`, `WebSeat.listen()`, the "old app" line, and the page's `app=fineprint` mode (`main.ts:102`, its CSS) | `DEPRECATED(CON-38)` on `app=fineprint`, added in table PR 1 |

- **Why PR 4 can delete the WebView** (Stas, 2026-12-04): CON-37 closes on today's app first, so the phone never needs the page again. Between PR 4 and PR 8 the native table plays without Who's where, Map or People; a run in that time that needs them is an all-AI run on the Mac, or waits for them.
- **If CON-37 is not played by the time PR 4 is ready,** PR 4 waits for it rather than bringing the switch back.
- **CON-38 grows** by the page's `app=fineprint` mode and by a `--seat-lan` table no longer serving the page's files (which is what closes the art gate, §7), and loses `chromeOf` and its test (§6.1). Nothing on the app side joins it. That edit goes into the row when rows are written.
- **The page stays**, frozen, in nat20-table for the browser seat (`--seat web`) and as the source of the goldens. Whether it ever leaves is a later decision.
- **The last-table link** sits in `UserDefaults` today with its seat and relay tokens. It moves to the Keychain with `SignIn`'s `SecretStore` in PR 4: the tokens only live as long as the run, but a token is a token. The links of the stories lie there too, in one item, by the run's id (`Stories/Shelf.swift`).

## 10. PRs

The order is design §14's, with its two `table:` PRs before PR 1 (the pause leaves; the QR on the Mac). This design adds only what each PR carries of the above:

| PR | Adds from this file |
|---|---|
| 1 `table:` | lossless `resume` (past `unnarrated` and `ask` replayed in place) with its live-equals-resumed test (§5.2); `hello` carries the last event `seq` (§4.2); tapes with page actions, `screens:golden` and `screens:check`, checkpoints, `words.json` and `wire.json`, the art route with the header token, the CON-38 marks off `chromeOf` and onto `app=fineprint` |
| 2 `app:` Seat | `SeatMessage`, `TableEvent`, `Prompt`, `Intent`, `SeatClient`, `Tape`, `Wire.generated.swift`; `SeatTests` (the hand-written types gave way to the generated `Wire` in CON-48) |
| 3 `app:` Screen | `Screen`, `Action`, `reduce` and the ported rules, `Feed`, `Words.generated.swift`, `pull-goldens.sh`, the two custom lint rules, `goldens-drift`; `ScreenTests` |
| 4 `app:` frame and entry | `AppFlow`, `TableStore`, notices, `Scanner`, `ArtCache`, Settings; the link to the Keychain; the WebView, `ConnectScreen` and the spike out (after CON-37, §9); the UI test target |
| 5 to 8 | each feature's fields in `Screen` with their tests on a tape (§6.3), and its views, with previews from tapes and its tour pictures |
| 9 Developer | the recorder writes tapes (§6.1), the counts from `Feed` and `Carrier`, the reduce and rebuild times (N3, N4), "Paste a link"; no "Native table" switch (§9) |

## 11. Trade-offs, and when to look again

| Choice | Paid | Look again when |
|---|---|---|
| Swift first, page frozen (Stas, 2026-12-04) | a new rule is checked by its own Swift tests only, and the browser seat falls behind the phone | a bug reaches the phone that a second copy of the rule would have caught, or someone needs the browser seat to play a new feature |
| Decode only what the reducer reads | a renamed field the reducer needs shows up as a golden failure, not a compile error | the hash covers event bodies (PR 1) and a schema exists to generate from |
| Checkpoints, not every step | a wrong screen that is right again by the next checkpoint goes unseen | a bug is found on the phone that the goldens passed; add its step as a cut point |
| No game state on the phone | a rebuild from `seq` 0 after every kill | a run's tape passes 5,000 messages and N4 fails |
| One `Feed` actor for live and replay | a frame of lag on live messages | never, unless N3 fails |
| The reducer recognises a sheet or a refusal by the table's words (ported as is) | a reworded line breaks both reducers at once, caught by the goldens | the table gives those events a kind of their own; then both reducers read the kind |

## 12. Owed outside this file

- **A decision record in nat20-table**, superseding decision 0093 in part: the native table holds the display rules in Swift (0093's option C), the page's reducer is the oracle for the port and then frozen, and CLAUDE.md's Architecture paragraph follows it. Proposed in nat20-table #569 (decision 0113).
- **The rows**: design §14's PRs, with the notes of §9 for CON-38 and §5 of the design for AGT-159.
- **Not asked:** Vera (no line a player sees), Zoya (no pack, scene or card), Lev (no world mechanic; he read #13).
