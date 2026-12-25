# AGENTS.md

Codex reads this file when it reviews a PR here. `CLAUDE.md` holds the rules for writing and merging, and points to the design docs; `docs/quality-gates.md` holds what CI already fails. This file holds only what a reviewer should flag that CI does not.

`docs/brief.md` and `docs/system-design.md` describe the spike as first planned, with a Node table and the page in a `WebView`. The table is now Rust, in nat20-table, and the screens are native SwiftUI (`docs/picture-book-*.md`). Judge a PR against the code and the generated wire, never against those older paths.

## Code Review Rules

Do a full engineering review first: correctness, concurrency, error handling, resource leaks, security. The rules below add what this repo needs; they never narrow that review. Leave formatting, lint limits and naming to CI (`ci/lint.sh`), and visual taste to Stas. Breaking a rule below is P1, except under Keep it simple, which is P2.

### Races and lost state

For each `await`, ask what another task, a reconnect or the app leaving the screen can change before it returns.

- Flag an actor that checks its state, awaits, and then acts on the old answer; a callback or task of a closed socket or an earlier table that still changes the current one; and a task nobody cancels.
- Flag UI state changed off the main actor or left waiting for good after a failure, an error swallowed with nothing shown or retried, and `@unchecked Sendable` or `nonisolated(unsafe)` with no lock behind it.
- Flag an event applied twice, dropped or out of order across a reconnect, a call or player's answer sent twice, and the wrong seat or turn shown as the player's.
- Flag a test that relies on a sleep or on scheduling luck.

### Keep it simple

- Flag, with the shorter version named: an abstraction with one user (a protocol with one implementation outside tests, a generic with one type, a wrapper that only forwards), an option or parameter nobody sets, code for a case that cannot happen, a compatibility path nothing reads, and dead code the PR leaves behind. Judge what the PR adds, not what was there, and do not ask for a new abstraction to remove a small repetition.

### Wire and generated files

- `Seat/Wire.generated.swift`, `Launcher/Admin.generated.swift`, `Screen/Words.generated.swift` and `Tests/Goldens/` come only from `ci/pull-goldens.sh` or `ci/pull-admin.sh`, at the nat20-table commit named in `SOURCE` or `ADMIN_SOURCE`. Flag a hand edit, a generated file that changes without its source commit, or a wire type written by hand anywhere else. A wire change lands in nat20-table first; the app follows in its own PR.
- The client skips an unknown field or event kind, and refuses a `hello` whose version or hash differs. Flag decoding that fails on an unknown field or event, and any way around the hash check.

### The screen shows what the table sent

- `Sources/Screen` is a pure function of the table's events. The app never rolls, and never decides a hit, damage, a check or whose turn it is. Flag code that computes or guesses one, shows a number the table did not send, or keeps game state that a reconnect and the table's next events cannot rebuild.

### Tokens and the relay

- The ChatGPT access and refresh tokens live only in the Keychain (`SignIn/SecretStore`), and leave the device only in the `Authorization` header of a request to `api.openai.com`. Flag a token that reaches either wire, the table server, a log, `UserDefaults`, a file, an error's text or a test fixture. The seat token and the relay token stay apart, and neither is logged.
- The relay posts the table's body unchanged, adding only `Authorization`, and returns every SSE `data:` payload verbatim and in order, then one `done` with the status and the error `code`. Flag a payload reordered, merged, dropped or rewritten, a second `done`, or a call that runs on after its `cancel`.
- On a 401 the device refreshes and retries once, then sends `done 401`. A 429 or 403 passes its `code` through. Flag a retry loop, or a usage limit turned into a generic failure.
- A locked or backgrounded phone pauses the table and never ends it: calls in flight finish under background time, the sockets reconnect, and the seat goes on where it was. Flag a dropped socket treated as the end of the game, a seat or story lost on resume, or a task that outlives its table or session.

### What the player reads

- Flag navigation or accessibility that stops a player from finishing a step.
- Every table word comes from `Words` (`Words.generated.swift`), never copied into Swift by hand. The app's own words carry English and Russian both, and the Russian says «ты» to the player, never «вы». Flag a visible line in one language only, or a table word typed by hand.

### Private data

- Flag a player's words, a game's transcript or another person's data in a log, telemetry or a file the feature does not need.

### The Mac's table launcher

- The launcher runs programs by argument list through `Shell`, never as a shell string. The tools' listener answers only on `127.0.0.1` with a matching `Host`, no `Origin`, and its own token, kept in a file only its user can read. Flag any change that loosens one of these.

### Tests, gates and versions

- Tests use fakes only: a `URLProtocol` stub or a listener on `127.0.0.1`, never a real account, model or network. Flag a skipped, disabled or weakened test; a change the player sees or does differently with no test that fails without it; a `-uitest…` launch argument read outside a debug build; and a `swiftlint:disable` with no reason on its line.
- `MARKETING_VERSION` in `ios/FinePrint/project.yml` changes only in an `app: Release 0.X.Y` PR, together with its `CHANGELOG.md` section. Flag it changed anywhere else.
- Flag a new dependency that is not pinned in `Package.resolved` or is under GPL, AGPL, LGPL or CC-BY-SA, and any change that weakens `ci-ok`, `stas-gate` or `lgtm.yml`.
