# The table in the Mac's menu bar: screens and how it is built

- **Status:** Proposed, 2026-12-18. Stas said go in the thread on 2026-12-19 («Сразу добавляй MCP в требования и поехали», then «и выбор героя с красивой аватаркой»): the tools for Claude (§5.1) and the choice of a hero by face (§3.2) were added that hour, and the build started. Merging this PR is his acceptance; until he says otherwise the four choices of §8 stand as recommended.
- **Asked by:** Stas, 2026-12-18: «Покажи QR на последнюю сборку стола с созданием персонажа», then «Может быть нам пора уже сделать widget на mac для этого простой?».
- **Drawn on:** the canvas, page "Menu bar": https://claude.ai/artifact/QdTgMytUhzNxjBbZvYmtXw#page-menubar (first row: the mark, no table open with the faces of who you play, a hero of the book chosen, opening, the code, a phone at the table, the book closed; second row: the build failed, the first run, Settings, two boards in the dark theme).
- **Builds on:** nat20-table's `nat20` command line and its `/admin` routes (`docs/design/rust-table-design.md` §5.4, `crates/nat20-seat-contract/src/admin.rs`); the arrivals book and a made hero at the seat (CON-90, CON-92); this repo's `picture-book-design.md` (tokens, type, marks, glass on controls only) and `quality-gates.md`. Checked on table `main` a006c20 and app `master` 02d3d0c.

## 1. Summary

Today a table on Stas's Mac is opened by asking Claude: a thread connects to the Mac, pulls, builds, starts `nat20 serve`, runs `nat20 new` and opens the QR code as a picture. This design replaces that with a mark in the Mac's menu bar, **Fine Print Table**. One press on a line pulls `main`, builds the table, starts it and shows the code the iPhone scans. Claude gets the same buttons as tools (MCP, §5.1), so a thread asked for the code makes one call instead of working a shell.

It is not a widget: a macOS widget cannot start a program, and a menu-bar app can.

It is the developer's tool for the Mac that holds the nat20-table checkout and Rust. No player sees it, and it is English only. **Would Vera get through this alone? No, and she is not meant to:** her table is the one in the cloud (table decisions 0128 and 0141), where the phone opens a table itself and no Mac is involved.

## 2. What Stas would ask of it (scope litmus)

| What he types to Claude today | With the menu |
|---|---|
| «Покажи QR на последнюю сборку стола с созданием персонажа» | Press "The arrivals book". |
| «Запусти Мельницу с моим героем» | Press the hero's face, then "The Silent Mill". |
| «Покажи QR ещё раз» | Open the menu: the code is there, or behind "Show the code". |
| «Останови стол» | "Stop the table". |
| «Это последний main? На каком он коммите?» | The small print at the foot: branch, commit, and how far `main` has moved. |
| «Поставь свежую сборку на телефон» | Not this tool (§6). |
| An all-AI run, a replay of a tape | Not this tool (§6): `nat20-dev play` does those, with their checks. |
| Any of the first five, still typed to Claude | The thread calls the menu's tool (§5.1), and the table shows in the menu as if a line had been pressed. |

Five of the first seven. The two it leaves need Xcode or have a tool already.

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

"Open a table", then who you play, then what can be opened.

**Who you play** is a row of faces, 54 pt circles as the app's `Portrait` cuts them, each with a name and one word under it. The first is the pack's own hero, with the drawn face the table serves for that seat. After it come the heroes the arrivals book wrote down, newest first, each with their trade; the row scrolls sideways when they do not fit. The chosen face wears a ring in the accent, and one told line under the row says who that is: "Korney, a human fighter of level 2. Written down on 18 December." The choice is kept for next time.

A hero of the book has no drawn face yet: drawing one is CON-91, still in the backlog. Until it lands the initial stands in, as everywhere in the app (`picture-book-spec.md` E2: never an empty frame). When CON-91 saves a face in the hero's folder, this row shows it with no change here.

**The adventures** are one line each (*The Silent Mill*, *Fair in Wend*, *The Way Back* today). Pressing a line does everything (§3.3), with the chosen hero at the human's seat. An adventure whose own hero is not the first face's says who in small print on its line.

**The arrivals book** is its own line under them, "Write down a new hero", with the book's language (English or Russian) in a small pull-down at its end. It asks for no hero, so the row of faces does not touch it.

The foot of every screen is two lines of small print: the branch and commit of the checkout, then one sentence. "Up to date." "3 newer commits on main. The next table is built from them." "Not main: the table is built from this branch as it stands." with "Switch to main".

### 3.3 Opening

"Opening the arrivals book", and four steps with a mark each: pulled, building, starting the server, opening the table. Under the step in hand, cargo's last line in the fixed-width face ("Compiling nat20-table v0.1.0"); cargo gives no count when it is not on a terminal, so none is shown. One told line: "A first build takes several minutes. After that, a few seconds." And "Cancel", which stops the step in hand and returns to the list.

### 3.4 The code

The table's title, its id in small print, "Waiting for a phone", and the code with the command line's own words under it: "Point the iPhone's camera at this code." The code is round (Stas, 2026-12-26), 308 pt across: dark dots on its own light paper in both themes, because a reversed code scans poorly, with an accent rim. In the middle stands the hero at the human's seat, the whole pencil figure (`GET /admin/heroes/{id}/doodle`), because a bust does not show the trade (Stas, the same day). The dots keep one square off the figure's outline, weapon and all, with no frame around it. The app's F stands there while there is no hero: at the arrivals book, for a hero nobody drew, on a table from before that route. The middle covers at most about a sixth of the code (a wide figure, an archer say, is drawn a little smaller), so the code carries error correction H, which reads with nearly a third gone. The dots outside its square only fill the circle. The picture Claude's tools give is the same one. Under it: "Copy the link" (for the app's Developer, Paste a link) and "Stop the table". The small print names the address the link carries: "The link names 192.168.1.20. The phone must be on this Wi-Fi."

### 3.5 A phone is at the table

Once a phone sits, the code folds away: "A phone is at the table", and "The Mac stays awake while the table is open." Two lines: "Show the code" brings it back for a phone that has to sit again, and "Stop the table". Stopping a game in play asks once, in the same window: "Stop the game?" with "Stop" and "Keep playing".

### 3.6 The game is over

When the arrivals book closes: "The book is closed", the new hero's face with the name and "Human fighter, level 2" beside it, "Korney is written down", and the one next step in the accent: **Play The Silent Mill as Korney** (the adventure opened last from the menu, else the first in the list). The step shows only once the table says which hero it saved (`TableInfo.hero`, §5); a book that closed without a saved hero says "The book is closed, but no hero was saved." with "Show the log". Under it, "Another table" returns to the list. When an adventure ends there is no next step: "The game is over" and "Another table".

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

Four groups, set as the app sets its three. **The table:** the checkout's folder (default `~/Code/nat20-table`), "The server's log", "Runs" (opens `runs/` in Finder). **This Mac:** "Open at login". **Claude:** "Tools for Claude" (on by default) and "Copy the setup command" (§5.1). **About:** the version and commit of the menu itself, the server's address and process id, and "Quit, and stop the table".

## 4. The rules behind the screens

1. **Every opening pulls and builds first.** `git fetch`; if the checkout is on `main` with nothing uncommitted, fast-forward it; then `cargo build --release --locked -p nat20-cli`, which takes seconds when nothing changed. There is no Update button. Newer commits found while a table is open come with the next one.
2. **The checkout is built as it stands.** On a branch, or with uncommitted changes, nothing is switched or stashed: the small print says so. "Switch to main" shows only when nothing is uncommitted, and does `git switch main` and the fast-forward. This is also how Stas plays a thread's branch before it merges: the thread leaves the checkout on it.
3. **One table at a time from the menu.** That keeps rule 1 simple: when the build changed, the server is restarted before the table opens, and nobody is playing on it. Tables opened from Terminal still show as lines and can be stopped.
4. **The menu keeps the server it started, and only that one.** It starts one with the first table, keeps it up between tables, restarts it when the binary changed, and stops it on Quit. It knows its own by the process id it was given at start, which it keeps; `~/.nat20/server.json` alone does not say who started a server. A server it did not start (one from Terminal, or one left by an earlier run of the menu that was killed) is used as it is: its tables show and can be stopped one by one, but the menu never stops the server itself without asking. When a new build needs a restart it asks once, naming every table that server holds and saying which are in play ("A server started outside the menu holds 2 tables, 1 in play: The Silent Mill. Stop them all and start the new build?"); "Keep it" opens nothing and says the new build waits. Quit leaves that server running. Its own server can hold more than the menu's table too, since `nat20 new` in Terminal reaches whatever server `~/.nat20/server.json` names: before it restarts or quits its own, the menu looks at every table, and if any besides its own is there it asks the same way ("The server holds 1 more table, opened outside the menu, in play: The Silent Mill. Stop it too and start the new build?"; on Quit, "… Stop it too and quit?", where "Keep it" quits and leaves the server running). The menu never says "server" outside Settings and these questions.
5. **The Mac stays awake while a table is open**, waiting or playing. A closed lid still sleeps.
6. **Claude's tools press the same buttons.** A tool call runs the same steps under the same rules, and the menu shows what it did: the opening and the code carry "Asked by Claude" in small print. A tool never stops a table a phone sits at unless the call says so in a field of its own.
7. **The menu looks when it is opened**, and every two seconds while it is open or a table is open: the tables, whether a phone sits, whether the game ended. It fetches `main` when opened, at most once a minute, so the small print is true.

## 5. How it is built

```
Claude Code on this Mac ── MCP over http://127.0.0.1:7421/mcp ──┐
                                                                ▼
Fine Print Table (menu-bar app, not sandboxed)
   │  runs: git, cargo, target/release/nat20 serve     (child processes)
   │  asks: http://127.0.0.1:<port>/admin               (token from ~/.nat20/server.json)
   ▼
nat20 serve  ──  the same table server as today; the phone reaches it as it does now
```

- **Where it lives.** Swift, in this repo: logic in a new `Launcher` module of `Packages/TableKit` (no views, tested with `swift test`), the window's views beside the app's in `TableUI` (they reuse `Theme`, `Mark` and the fonts), and a small target `mac/FinePrintTable` (`MenuBarExtra` with the window style, `LSUIElement`, no Dock icon). When a Mac client of the game exists, the menu can move into it; nothing here decides that.
- **Steps.** A `Launcher` actor holds one state (`idle`, `opening(step)`, `open(table)`, `failed(what, log)`) and runs the steps of rule 1 through a `Shell` protocol, so tests script it. `cargo` and `git` are found once through the login shell (`zsh -lc 'command -v cargo'`), because an app does not get Terminal's `PATH`. The server is started as `nat20 serve --repo <checkout>`, its output written to `~/Library/Logs/Fine Print Table/server.log`, and stopped with SIGINT, which is its clean stop.
- **Talking to the table.** Only `/admin`, on `127.0.0.1`, with the token and port from `~/.nat20/server.json`: `POST /admin/tables` (`NewTable` with `Arrivals { language }` or `Adventure { adventure, hero }`), `GET /admin/tables`, `GET /admin/tables/{id}` for the link again, `DELETE /admin/tables/{id}`. The code is drawn by Core Image from the link in `TableOpened` as the server gives it: the menu never reads or builds a link. Whether the phone can sit by it is the phone's parser's (`TableLink`, which takes `fineprint://table?…` today), so when CON-101 brings iroh links, the change that reads them on the phone comes with that work, and the menu draws the new link unchanged.
- **One change in nat20-table, contract first (Rule 1, additive under Rule 2).** Three routes, so the menu never reads the table's files: `GET /admin/adventures` (id and title of each adventure the checkout can play, and the hero its human's seat holds), `GET /admin/heroes` (each hero in the player's characters folder, newest first: id, name, species, trade, level, the day it was written down, and whether it has a face) and `GET /admin/heroes/{id}/face` (that character's drawn face as the seat's art route would serve it: the pack hero's from `portraits/`, a made hero's own once CON-91 draws one, 404 until then). And one field: `TableInfo` gains `hero?`, the id of the hero an arrivals table saved, set only once the save succeeded, so "Play … as" names this table's hero and not the newest in the folder. Reading them from disk here would mean knowing two pack formats (`adventure.json`, `campaign.json`), the character header, and where the content root is after CON-60. And `xtask gen` writes the `/admin` types to Swift, `generated/Admin.generated.swift` beside `Wire.generated.swift`; the Launcher PR's `ci/pull-admin.sh <table commit>` fetches it into the `Launcher` module and pins the commit in `ADMIN_SOURCE`, as `ci/pull-goldens.sh` does for `Wire.generated.swift`. No wire type is written by hand. Titles are what a player sees, and a hero's name, species, trade and level are the owner's view of the human's own hero, asked for on the owner's Mac with the admin token, so Rule 3 has nothing to hide here.
- **Before the first start** the list holds the arrivals book alone. After the server has answered once, the adventures and heroes are remembered in a JSON file in the app's support folder and shown while the server is down; a line the new build no longer has is refused by the server in its own words.
- **Signing and install.** Built on the Mac and signed to run locally: no sandbox (it runs `git` and `cargo`), no certificate that expires, never shipped. A thread builds and installs it through Remote Control when it changes, as threads install the phone's app.

### 5.1 Tools for Claude (MCP)

Asked by Stas on 2026-12-19. The menu-bar app is also an MCP server, so Claude Code on this Mac, and through it a thread that reaches the Mac by Remote Control, opens a table the way the menu does.

| Tool | Does | Answers with |
|---|---|---|
| `table_status` | Nothing but look | The state (no table, opening and its step, open, failed), the checkout's branch and commit and how far `main` has moved, the open table (title, id, waiting or playing or ended, whether a phone sits), the log's last lines after a failure |
| `table_choices` | Nothing but look | The adventures and the heroes, as the menu lists them |
| `open_table` | Rule 1's steps: pull, build, start, open. Takes `what` (`arrivals` or an adventure's id), and `hero` or `language` where they apply | The table, its link, and the code as a picture, once the table is open; the failed step and its last lines if it is not |
| `table_code` | Nothing but look | The open table's link and the code as a picture |
| `stop_table` | Stops the open table | What was stopped |

- **The same `Launcher`.** The tools call the actor the window calls, so there is one state and one set of rules (§4), and nothing a tool can do that a line cannot. With a table open, `open_table` is refused in words that name it, unless its game has ended. `open_table` and `stop_table` take `stop_game: true` to stop a table whose game is in play (state `playing`, whether or not a phone sits at it now: a locked phone leaves its seat but not its game); without it they refuse and say what is in play.
- **A long build.** `open_table` answers when the table is open or the opening failed. A caller that stops waiting loses nothing: the opening goes on, the mark shows it, and `table_status` has the answer.
- **What a tool returns.** The link carries the seat's token, as the picture a thread shows today does; the code is the same link as a PNG. The admin token and the ChatGPT sign-in never leave the Mac through a tool.
- **Transport.** Streamable HTTP on `127.0.0.1:7421`, served by the app itself, so the tools exist while the mark is in the menu bar (open at login keeps it there). It listens on the loopback address only and refuses a request that names another host or carries a web page's `Origin`, which keeps a page in a browser out. It asks for its own token, as `/admin` does: the app makes one at first start and keeps it in `~/Library/Application Support/Fine Print Table/mcp-token`, readable only by the user (mode 0600), so another account on the Mac cannot reach the tools.
- **Setup, once.** Settings, "Copy the setup command": `claude mcp add --transport http --scope user fine-print-table http://127.0.0.1:7421/mcp --header "Authorization: Bearer <token>"`, the token filled in. User scope, so every Claude Code session on the Mac has it, in any folder. The thread that installs the app runs it.
- **Library.** None: five tools over stateless JSON-RPC (`initialize`, `ping`, `tools/list`, `tools/call`) are a small handler of our own, so no dependency and no `Package.resolved` change (Rule 9), behind a loopback listener from Network.framework. The tools are tested by sending the handler JSON-RPC messages against the scripted `Shell` and a fake `/admin`.
- **Not built:** chats on claude.ai and in the Claude desktop app. claude.ai's connectors reach a server over the internet, and the desktop app's local servers speak over stdio; this one does neither.

Three things to check on the Mac, the first in the Launcher PR and the others in the menu's, each with a way out:

- **Remote Control and user-scope servers.** A thread's session on the Mac should list `fine-print-table` among its tools. If it does not, the same command goes in at project scope in the nat20-table checkout.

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
| Claude's tools as `nat20 mcp` in the table (Rust, stdio) | The official Rust SDK; works with the menu closed | A second place that pulls, builds and holds the server, with its own state: a table opened by Claude would not be the menu's |
| Its own worktree, always at `main` | "Latest main" is always true; never meets a thread's uncommitted work | A second build folder of several GB and a cold first build; `.env` and `runs/` live in the checkout; a branch could not be played before it merges |

## 8. Choices for Stas

Each has a recommendation; a merge takes all four as recommended. Two more were made while adding what he asked for on 2026-12-19, and are his to turn over: a hero of the book shows the initial until CON-91 draws faces (§3.2), and the tools live in the menu-bar app, not in `nat20` (§5.1, §7).

1. **What is built:** the checkout as it stands, fast-forwarded when it is on a clean `main` (recommended), or the menu's own copy always at `main`?
2. **How many tables:** one at a time from the menu (recommended), or several side by side?
3. **Language:** English only (recommended), or Russian too?
4. **Name:** "Fine Print Table" (recommended)?

## 9. PRs, tests and the exit

Rows: nat20-table `tasks/`, written when the build started.

| PR | Carries | Tested by |
|---|---|---|
| 1 `table:` | `GET /admin/adventures`, `GET /admin/heroes`, `GET /admin/heroes/{id}/face`, the `/admin` types in Swift from `xtask gen` | a test with no model: the server's admin tests and the contract's fixtures |
| 2 `app:` Launcher | `ci/pull-admin.sh` fetching the admin types, the state, the steps behind `Shell`, the `/admin` client, the server it owns and one it found, the remembered list, the five tools | a test with no model: a scripted `Shell`, a fake `/admin` on `127.0.0.1`, the tools' JSON-RPC messages |
| 3 `app:` the menu | the target, the screens checked against the canvas page in light and dark, the faces, the code, staying awake, open at login, the MCP listener and its setup command, a CI job that builds it | a person: the exit below |

**Exit:** on his Mac, with no Terminal and no thread, Stas presses "The arrivals book", scans the code with his iPhone, makes a hero, presses "Play The Silent Mill as …" and sits at that table. Then, asked in a thread for a table's code, Claude opens one with `open_table` and the thread shows the picture, with no shell command.

## 10. Owed outside this file

- **A decision record in nat20-table** for §7 and §8, with the rows.
- **A drawn face for a hero of the book** is CON-91 (backlog, P2, about $0.03 a sheet by decision 0143). It is what would put a face on every circle of §3.2; this design does not pull it forward.
- **Not asked:** Vera (no line a player sees; her litmus is answered in §1), Zoya (no pack, scene or card), Lev (no world mechanic).
