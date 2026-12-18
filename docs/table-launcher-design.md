# The table in the Mac's menu bar: screens and how it is built

- **Status:** Proposed, 2026-12-18, for Stas's review. No code and no task rows until he accepts it.
- **Asked by:** Stas, 2026-12-18: «Покажи QR на последнюю сборку стола с созданием персонажа», then «Может быть нам пора уже сделать widget на mac для этого простой?».
- **Drawn on:** the canvas, page "Menu bar": https://claude.ai/artifact/QdTgMytUhzNxjBbZvYmtXw#page-menubar (first row: the mark, no table open, who you play, opening, the code, a phone at the table, the book closed; second row: the build failed, the first run, Settings, two boards in the dark theme).
- **Builds on:** nat20-table's `nat20` command line and its `/admin` routes (`docs/design/rust-table-design.md` §5.4, `crates/nat20-seat-contract/src/admin.rs`); the arrivals book and a made hero at the seat (CON-90, CON-92); this repo's `picture-book-design.md` (tokens, type, marks, glass on controls only) and `quality-gates.md`. Checked on table `main` a006c20 and app `master` 02d3d0c.

## 1. Summary

Today a table on Stas's Mac is opened by asking Claude: a thread connects to the Mac, pulls, builds, starts `nat20 serve`, runs `nat20 new` and opens the QR code as a picture. This design replaces that with a mark in the Mac's menu bar, **Fine Print Table**. One press on a line pulls `main`, builds the table, starts it and shows the code the iPhone scans.

It is not a widget: a macOS widget cannot start a program, and a menu-bar app can.

It is the developer's tool for the Mac that holds the nat20-table checkout and Rust. No player sees it, and it is English only. **Would Vera get through this alone? No, and she is not meant to:** her table is the one in the cloud (table decisions 0128 and 0141), where the phone opens a table itself and no Mac is involved.

## 2. What Stas would ask of it (scope litmus)

| What he types to Claude today | With the menu |
|---|---|
| «Покажи QR на последнюю сборку стола с созданием персонажа» | Press "The arrivals book". |
| «Запусти Мельницу с моим героем» | Pick the hero on the line "The Silent Mill", press the line. |
| «Покажи QR ещё раз» | Open the menu: the code is there, or behind "Show the code". |
| «Останови стол» | "Stop the table". |
| «Это последний main? На каком он коммите?» | The small print at the foot: branch, commit, and how far `main` has moved. |
| «Поставь свежую сборку на телефон» | Not this tool (§6). |
| An all-AI run, a replay of a tape | Not this tool (§6): `nat20-dev play` does those, with their checks. |

Five of seven. The two it leaves need Xcode or have a tool already.

## 3. The screens

The menu is one small window under the mark, 344 pt wide. Its frame is the system's glass, as every control in the app is; the lines, the code and the log sit on paper cards. Type and colour are the app's: Literata for what is told, the system face for controls, Lucide marks always beside a word, the accent only for the one next step. Light and dark follow the system.

### 3.1 The mark

The app's keycap with its F, as a one-colour template image, so the system tints it for a light or a dark bar. It says the state by shape, with no colour and no text:

| Shape | Means |
|---|---|
| Outline | No table is open. |
| Outline with three dots | Opening: pulling, building or starting. |
| Filled | A table is open, waiting or playing. |
| Outline with a dot at the corner | It needs you: the build failed, or the server stopped by itself. |

A long first build is the reason for the middle shape: the menu closes when Stas clicks elsewhere, and the mark turning solid tells him the code is ready.

### 3.2 No table open

"Open a table", then one line for each thing that can be opened. The first is always **The arrivals book**, with the book's language (English or Russian) in a small pull-down at its end. Under it, one line per adventure the build has (*The Silent Mill*, *Fair in Wend*, *The Way Back* today), each with a pull-down for who you play: "The pack's hero", or a hero the arrivals book wrote down. The pull-downs are the system's own menus; the choice is kept for next time.

Pressing a line does everything (§3.3). The pull-down only changes what the line will open.

The foot of every screen is two lines of small print: the branch and commit of the checkout, then one sentence. "Up to date." "3 newer commits on main. The next table is built from them." "Not main: the table is built from this branch as it stands." with "Switch to main".

### 3.3 Opening

"Opening the arrivals book", and four steps with a mark each: pulled, building, starting the server, opening the table. Under the step in hand, cargo's last line in the fixed-width face ("Compiling nat20-table v0.1.0"); cargo gives no count when it is not on a terminal, so none is shown. One told line: "A first build takes several minutes. After that, a few seconds." And "Cancel", which stops the step in hand and returns to the list.

### 3.4 The code

The table's title, its id in small print, "Waiting for a phone", and the code on a paper card with the command line's own words under it: "Point the iPhone's camera at this code." The code is dark squares on light paper in both themes, because a reversed code scans poorly. Under it: "Copy the link" (for the app's Developer, Paste a link) and "Stop the table". The small print names the address the link carries: "The link names 192.168.1.20. The phone must be on this Wi-Fi."

### 3.5 A phone is at the table

Once a phone sits, the code folds away: "A phone is at the table", and "The Mac stays awake while the table is open." Two lines: "Show the code" brings it back for a phone that has to sit again, and "Stop the table". Stopping a game in play asks once, in the same window: "Stop the game?" with "Stop" and "Keep playing".

### 3.6 The game is over

When the arrivals book closes: "The book is closed", "Korney is written down", and the one next step in the accent: **Play The Silent Mill as Korney** (the adventure opened last from the menu, else the first in the list). Under it, "Another table" returns to the list. When an adventure ends there is no next step: "The game is over" and "Another table".

### 3.7 When it goes wrong

| What happened | What the menu says |
|---|---|
| The build failed | "The build failed", "No table was opened.", cargo's last error lines on a card, and "Try again", "Copy the log", "Show the whole log". |
| GitHub cannot be reached | The pull step reads "Could not reach GitHub: building what is here", and it goes on. |
| The server stopped by itself | "The table stopped", the log's last lines, "Open it again". |
| The server will not start, or `/admin` does not answer in 20 seconds | The same screen as a failed build, with the server's log. |
| A table is open and a line is pressed | "Stop The arrivals book and open The Silent Mill?" A table whose game has ended is cleared without asking. |
| The first run: no checkout at the set path, or no `cargo` | "Where is the table?", the two facts with "Found" or "Not found", and "Choose another folder". |

The table itself never says a player typed it wrong, and neither does this: every line here says what happened and what can be pressed next.

### 3.8 Settings

Three groups, as in the app. **The table:** the checkout's folder (default `~/Code/nat20-table`), "The server's log", "Runs" (opens `runs/` in Finder). **This Mac:** "Open at login". **About:** the version and commit of the menu itself, the server's address and process id, and "Quit, and stop the table".

## 4. The rules behind the screens

1. **Every opening pulls and builds first.** `git fetch`; if the checkout is on `main` with nothing uncommitted, fast-forward it; then `cargo build --release --locked -p nat20-cli`, which takes seconds when nothing changed. There is no Update button. Newer commits found while a table is open come with the next one.
2. **The checkout is built as it stands.** On a branch, or with uncommitted changes, nothing is switched or stashed: the small print says so. "Switch to main" shows only when nothing is uncommitted, and does `git switch main` and the fast-forward. This is also how Stas plays a thread's branch before it merges: the thread leaves the checkout on it.
3. **One table at a time from the menu.** That keeps rule 1 simple: when the build changed, the server is restarted before the table opens, and nobody is playing on it. Tables opened from Terminal still show as lines and can be stopped.
4. **The server is the menu's to keep.** It starts with the first table, stays up between tables, restarts when the binary changed, and stops on Quit. The menu never says "server" outside Settings. A server already running from Terminal is taken over as it is: the menu shows its tables, and stops it with the same signal Ctrl+C sends when a new build needs a restart.
5. **The Mac stays awake while a table is open**, waiting or playing. A closed lid still sleeps.
6. **The menu looks when it is opened**, and every two seconds while it is open or a table is open: the tables, whether a phone sits, whether the game ended. It fetches `main` when opened, at most once a minute, so the small print is true.

## 5. How it is built

```
Fine Print Table (menu-bar app, not sandboxed)
   │  runs: git, cargo, target/release/nat20 serve     (child processes)
   │  asks: http://127.0.0.1:<port>/admin               (token from ~/.nat20/server.json)
   ▼
nat20 serve  ──  the same table server as today; the phone reaches it as it does now
```

- **Where it lives.** Swift, in this repo: logic in a new `Launcher` module of `Packages/TableKit` (no views, tested with `swift test`), the window's views beside the app's in `TableUI` (they reuse `Theme`, `Mark` and the fonts), and a small target `mac/FinePrintTable` (`MenuBarExtra` with the window style, `LSUIElement`, no Dock icon). When a Mac client of the game exists, the menu can move into it; nothing here decides that.
- **Steps.** A `Launcher` actor holds one state (`idle`, `opening(step)`, `open(table)`, `failed(what, log)`) and runs the steps of rule 1 through a `Shell` protocol, so tests script it. `cargo` and `git` are found once through the login shell (`zsh -lc 'command -v cargo'`), because an app does not get Terminal's `PATH`. The server is started as `nat20 serve --repo <checkout>`, its output written to `~/Library/Logs/Fine Print Table/server.log`, and stopped with SIGINT, which is its clean stop.
- **Talking to the table.** Only `/admin`, on `127.0.0.1`, with the token and port from `~/.nat20/server.json`: `POST /admin/tables` (`NewTable` with `Arrivals { language }` or `Adventure { adventure, hero }`), `GET /admin/tables`, `GET /admin/tables/{id}` for the link again, `DELETE /admin/tables/{id}`. The code is drawn by Core Image from the link in `TableOpened`, whatever that link is, so the iroh links of CON-101 need nothing here.
- **One change in nat20-table, contract first (Rule 1, additive under Rule 2).** Two routes, so the menu never reads the table's files: `GET /admin/adventures` (id and title of each adventure the checkout can play) and `GET /admin/heroes` (id and name of each hero in the player's characters folder, newest first). Reading them from disk here would mean knowing two pack formats (`adventure.json`, `campaign.json`), the character header, and where the content root is after CON-60. And `xtask gen` writes the `/admin` types to Swift beside `Wire.generated.swift`, which `ci/pull-goldens.sh` already fetches; no wire type is written by hand. Titles and hero names are what a player sees, so Rule 3 has nothing to hide here.
- **Before the first start** the list holds the arrivals book alone. After the server has answered once, the adventures and heroes are remembered in `UserDefaults` and shown while the server is down; a line the new build no longer has is refused by the server in its own words.
- **Signing and install.** Built on the Mac and signed to run locally: no sandbox (it runs `git` and `cargo`), no certificate that expires, never shipped. A thread builds and installs it through Remote Control when it changes, as threads install the phone's app.

Two things to check on the Mac in the first app PR, each with a way out:

- **The firewall.** If macOS's firewall is on, a freshly built `nat20` may ask "accept incoming connections?" after every build. If it does, the build step signs the binary with one local identity so the answer holds.
- **Open at login.** `SMAppService` may refuse an app signed only to run locally. If it does, the setting writes a LaunchAgent instead.

## 6. What it does not do

- **Put the app on the phone.** That needs Xcode and signing, and stays with threads. When the table's wire is newer than the phone's app, the app already has a notice for it (`picture-book-spec.md` F7).
- **All-AI runs, replays, rosters, a chosen party.** `nat20-dev play` and `nat20 new` keep them.
- **A notification when the code is ready.** The mark says it. Add one only if the mark proves too quiet.
- **Russian.** A developer's tool, like the app's Developer screen.
- **The cloud.** When tables open in the cloud (0128, 0141), the phone opens them itself; this menu stays the way to play a build that is not deployed.

## 7. Options considered

| Option | For | Against |
|---|---|---|
| **A menu-bar app in this repo** (proposed) | Can run the build and hold the server; shows the code in our type; Swift, tests and CI are here already | A second small target to keep building |
| A macOS widget | On the desktop at a glance | Cannot start a program; it would still need this app behind it |
| A SwiftBar or xbar script | An afternoon's work | A third-party app to install; plain menu rows, no code window in our style, no state machine to test |
| A tray icon inside `nat20` (Rust) | No second program | New crates in the table for one Mac; cannot rebuild the binary it is running from |
| Its own worktree, always at `main` | "Latest main" is always true; never meets a thread's uncommitted work | A second build folder of several GB and a cold first build; `.env` and `runs/` live in the checkout; a branch could not be played before it merges |

## 8. Choices for Stas

Each has a recommendation; a merge takes all four as recommended.

1. **What is built:** the checkout as it stands, fast-forwarded when it is on a clean `main` (recommended), or the menu's own copy always at `main`?
2. **How many tables:** one at a time from the menu (recommended), or several side by side?
3. **Language:** English only (recommended), or Russian too?
4. **Name:** "Fine Print Table" (recommended)?

## 9. PRs, tests and the exit

Rows are written only after this is accepted.

| PR | Carries | Tested by |
|---|---|---|
| 1 `table:` | `GET /admin/adventures`, `GET /admin/heroes`, the `/admin` types in Swift from `xtask gen` | a test with no model: the server's admin tests and the contract's fixtures |
| 2 `app:` Launcher | the state, the steps behind `Shell`, the `/admin` client, the remembered list | a test with no model: a scripted `Shell` and a fake `/admin` on `127.0.0.1` |
| 3 `app:` the menu | the target, the screens checked against the canvas page in light and dark, the code, staying awake, open at login, a CI job that builds it | a person: the exit below |

**Exit:** on his Mac, with no Terminal and no thread, Stas presses "The arrivals book", scans the code with his iPhone, makes a hero, presses "Play The Silent Mill as …" and sits at that table.

## 10. Owed outside this file

- **A decision record in nat20-table** for §7 and §8, with the rows, once Stas has answered.
- **Not asked:** Vera (no line a player sees; her litmus is answered in §1), Zoya (no pack, scene or card), Lev (no world mechanic).
