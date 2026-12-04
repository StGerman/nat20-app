# The picture book on the iPhone: product spec

- **Status:** Proposed, 2026-12-04. For Stas's review; no task rows until he accepts it.
- **What it is:** what each screen does, the states it can be in, and how we know it works. Pixels, type and colour stay in the design (`docs/picture-book-design.md`, nat20-app #13 at `cd17747`) and the canvas (https://claude.ai/artifact/QdTgMytUhzNxjBbZvYmtXw). Where this file and the design differ on behaviour, this file wins and the design gets fixed; on looks, the design wins.
- **Then:** once Stas accepts this, the canvas is updated once, from §8.

## 1. Problem

The Fine Print app is a frame around the table's web page. Stas decided on 2026-12-03 and 2026-12-04 that the table on the iPhone is native SwiftUI: four pages (Story, Who's where, Map, People), with the screens before the table (sign-in, the table link, Settings) and a developer screen in the same style. Today the app has one system form for the link and the account, no settings, no credits, and a sign-in that can be skipped into a table that cannot move.

## 2. Goals

1. Stas plays *The Silent Mill* scenes 1 and 3 on his iPhone on the native table, with no WebView, and the screen never shows a line before the Narrator has told it.
2. The Swift screen equals the page's screen on every recorded moment: zero differences against the goldens nat20-table writes (design §4).
3. A signed-in player with a copied link is at the table in two taps (Paste, Sit at the table); a returning player in one (Last table).
4. Every player-facing line on these screens has been read by Vera, and none tells the player they typed it wrong or to type a command.
5. The WebView is deleted from the app after the first native scene (Stas, decision 4 in design §15).

## 3. Non-goals

| Not here | Why |
|---|---|
| The Mac layout | CON-39; `TableUI` is shared, the wide window is drawn there (design §13) |
| A list of tables to sit at; the link moving to the developer screen | Needs a deployed table server; designed with it (Stas, 2026-12-04) |
| Dynamic Island, Live Activity, "Whose turn?" | No row until Stas asks (design §13) |
| Tap the plan to move; the chrome die | Needs a wire intent with a point; die is wireframe only (decision 5) |
| More settings: voice, die, language, text size | Three groups and no more (Stas, 2026-12-04); text size, motion and language follow the phone |
| A pause control at the table | Removed by Stas on the canvas, 2026-12-04 (§5.6) |
| Tutorials and one-time hints | None in this design; the map legend is the accepted legend, not a hint (party-map §6.1) |
| Vera's two stops: a Claude Pro plan, and how the game gets onto a Mac | Decision 0091 (Stas) and Friends and Family; quoted in design §16 |
| The agent loop on the phone ("4b") | Its own decision (design §4) |

## 4. Who

- **The player:** the one human at the table, on an iPhone, in English or Russian. Litmus: Vera (never played, never used Terminal).
- **The developer:** Stas, at the table with developer mode on, catching a moment to turn into a fixture.

## 5. Requirements

P0 unless marked. Each row is checkable; the layer that checks it is in §6.

### 5.1 Where the app opens

| State | Shows | Leaves by |
|---|---|---|
| Signed out | Sign in | A finished sign-in → Table link (a link from another app that was waiting asks its question first, A2) |
| Signed in, no table | Table link | Sit at the table → the table; Sign out → Sign in |
| At a table | The four pages | Leave → Table link; Sign out → stays at the table with the signed-out notice |

- **A1.** The table link is never shown while signed out. *Change from today*: the link and the account are on one form now.
- **A2.** A link opened from another app asks first ("Sit at this table?" with its line, as today). While signed out, the question waits and appears right after the sign-in. At another table, yes leaves that table.
- **A3.** A relaunched app that is signed in opens on Table link, with "Last table" when there was one; it never sits down by itself.

### 5.2 Sign in

- **S1.** One action: "Sign in with ChatGPT". While it runs the button reads "Signing in…" and takes no second tap.
- **S2.** A sign-in that fails shows "The sign-in did not work. Try again." over the button. *Change from today:* a sign-in sheet the player closes is not a failure; the screen returns to its first state with no line.
- **S3.** The button carries OpenAI's mark only once OpenAI has said yes (open question 1). Until then it ships with the words alone. Either way the mark is never tinted or redrawn.
- **S4.** The line under the name says who plays the others and on whose plan, as design §9 has it.

### 5.3 Table link

- **L1.** "Paste" is the system paste control: no "Allow Paste" prompt.
- **L2.** "Sit at the table" is inactive until the field holds text. A text that is not a table link shows "That is not a link to a table. Copy it again on the Mac." under the field and keeps the text; it never clears what the player pasted.
- **L3.** "Last table: <Mac name>" appears only when there was a last table; the name has no `.local`.
- **L4.** "Settings" opens Settings (§5.4).

### 5.4 Settings

A sheet, from Table link and from the table's top right. Closed by "Done" or a swipe down. At the table, the table keeps playing under it.

| Group | Row | Does |
|---|---|---|
| ChatGPT | Signed in · "Playing on your ChatGPT plan." | Nothing; it is a statement |
| | How much of your plan is left | Opens chatgpt.com/settings/usage in a browser sheet over the app |
| | Sign out | Signs out at once, no confirmation (nothing is lost; A1 and the notice handle it) |
| Reading | Appearance: As on the phone, Light, Dark | Applies at once to every screen, the map's dark sheet included; kept across launches |
| | Vibrate when it is your turn | On by default; one light vibration when a question opens for the player, nothing on others' turns |
| About | Version | Shows the version; seven taps turn developer mode on (§5.5) |
| | Credits and licences | A page with the SRD 5.2.1 attribution from nat20-table `NOTICE.md` word for word, Literata's OFL, the marks' ISC licence |
| | Developer | Only while developer mode is on |

- **T1.** Nothing else is in Settings. A new row is a new decision for Stas.

### 5.5 Developer mode

- **D1.** A state of the app: on in a debug build; in any build, on after seven taps on "Version" (the Developer row appears as the sign it took). Off by its own switch, the first row of the Developer screen.
- **D2.** While on: a "Developer" row in Settings, and a "Dev" capsule under "Settings" at the table that opens the Developer screen as a sheet at half height over the live table. While off: neither exists, and nothing at the table differs from a player's build.
- **D3.** Rows as design §7.6: the table (host, port, socket, wire version, hash match, run), the seat (last `seq`, held lines, open ask, faults with their log), the relay (calls carried, last call's time, when the sign-in refreshes). Never a token.
- **D4.** "Record this table" records the seat's messages and the app's own actions in order, in the form the golden script replays; "Share the recording" hands the file to the system share sheet. English only; not Vera's.

### 5.6 The table's frame

- **F1.** Top: leave on the left, the place (or the fight's turn line) in the middle, "Settings" with its mark on the right. No pause control (Stas on the canvas, 2026-12-04: «Убираем паузу и вместо нее Dev или даже Settings»).
- **F2.** Leave returns to Table link at once, no confirmation. The table on the Mac waits while no phone carries it; "Last table" brings the player back to the same moment (the screen is rebuilt from `seq` 0, only unsent typing is lost).
- **F3.** Bottom bar of four with words; the swipe runs Story, Who's where, Map, and People opens from the bar only. A dot on Map from the start of a game until the map is first opened, and on new ink; a dot on Story when a question opens while the player is elsewhere.
- **F4.** The dock follows the open question as design §7.1's table has it; on Map and People it folds to one line while a question or a card is open, and a tap on it returns to Story.
- **F5.** A paused table (paused from another window, such as the page in a browser on the Mac) shows "Paused on the Mac." in the dock with one button, "Go on", that resumes it. The phone never pauses a table by itself. Vera read a bare "Paused" and asked "Who paused it, me or the game? Why? Have I lost anything?" (§11).
- **F6.** The phone takes no typed commands. What the field holds is the player's words. No line on the phone asks the player to type a command: the table's paused lines ("Paused. Type /pause to go on." and its two siblings) need seat wording without the command (a `table:` change, open question 3).
- **F7.** Notices over the table, as today: no connection, signed out (with "Sign in with ChatGPT"), another phone took the seat, the table is newer than the app. The screen beneath stays readable and nothing on it moves until the notice clears.

### 5.7 The four pages

- **P1. Story.** One row per kind of line (design §7.2). A new place opens a chapter: its picture, or its title page when there is none. The first time a person is met, their face starts the line. Names open the person's card; "Roll no. 11" opens what was rolled and by whom. The die shows the player's own roll once per roll, with the engine's number.
- **P2. Who's where.** The place's painted plan when there is one, else the table's layout; tokens with "you" on the player. On the player's turn the reach shows with "You can get here this turn"; moving is still chosen in the dock. On the road: the leg and the watch, and a link to Map.
- **P3. Map.** Exactly MAP-40 PR 4 (party-map design §6, §10.9), legend included and always shown, as accepted. "New ink on the map." in the story, with "Show", opens the map at that note.
- **P4. People.** Grouped as the table groups them today. A face only once met: a person only heard of gets an initial in a dashed ring. The card shows what the table recorded, never more. The hero's portrait in the dock opens the sheet.

### 5.8 The screen is built on the phone

- **R1.** One pure Swift function builds the screen from the seat's messages and the app's own three actions (answered, roll shown, seat taken); no view changes it.
- **R2.** Never ahead of the telling: another creature's engine line, a death and a map line appear only after the narration that covers them.
- **R2a.** Never stuck behind a telling that did not come: held engine lines are shown when the table says the narration failed (`unnarrated`) and when it asks the player, as the page releases them today.
- **R3.** An unknown event kind is skipped. A known kind that fails to decode or apply stops the screen where it was, shows the version notice, keeps the last good `seq` and logs the fault.
- **R4.** No random number and no roll result anywhere in the app (Rule 4); the screen holds only what the table sent this seat (Rule 3).

### 5.9 Everywhere

- **E1.** Light and dark, English and Russian, default and largest Dynamic Type, Reduce Motion (fades only, no parallax, no map draw-in), VoiceOver reads the speaker first and never reads a new line over the player's choice.
- **E2.** A picture, plan or portrait that fails to load shows its description line, the title page or the name alone; never an empty frame.

### 5.10 Later (P2, built so as not to block them)

The Mac's wide window; the table list once a table server is deployed; the Live Activity; a collapsible map legend if Stas wants one (open question 2).

## 6. How we know

| Goal or row | Measure | Target | Lowest layer |
|---|---|---|---|
| Goal 2, R1 | Swift screens against the goldens (Mill s1, s3, a road card, the come-back moments of design §12) | 0 differences | test, no model (SwiftPM) |
| Goal 1, R2 | Each held line, death and map line, cut at the message before its narration | 0 shown early | test, no model |
| R2a | A recording of each release (`unnarrated`, the next question) | held lines shown | test, no model |
| R3 | Recorded messages decode; unknown kind skipped; bad known kind stops at the version notice | all pass | test, no model |
| A1 to A3, S1, S2, L2, F2, F5, D2 | The entry states, a closed sign-in sheet, a refused link, leave and return, a paused recording, developer mode on and off | all pass | UI test on the simulator |
| Goal 3 | Taps from a copied link to the table; from launch to the last table | 2; 1 | UI test on the simulator |
| E1 | Simulator tour pictures of every page and state in §8, both themes and languages | reviewed | a person |
| Goal 4 | Vera reads the lines of §7 | no stop of her own on these screens' words; her two known stops are outside (§3) | Vera, then a person |
| Goal 1 | Stas plays Mill s1 and s3 on his iPhone with developer mode on; the Developer screen shows 0 faults at the end | done | a person |
| Goal 5 | The WebView, its switch and `TableScreen`'s page path are gone from the app | after the first native scene | the PR that deletes them |

## 7. Words

New since Vera's last read, or never read by her: "Settings", "Done", "Go on", "Paused on the Mac.", "How much of your plan is left", "Vibrate when it is your turn", "Version", "Credits and licences", "Last table: stas-air". She read them with this spec (§11), with "Paused" where "Paused on the Mac." now stands. Everything else is in `Words.swift`, the table's `UI_WORDS`, or the party-map design §6.3, and is unchanged. The Russian lines come with the PR that adds them and go to Vera again.

## 8. What the canvas owes, once this is accepted

The canvas draws each screen in one state. Drawn once, after acceptance, light and dark:

1. Sign in: signing in, and the failure line. The button with words alone (S3).
2. Table link: first visit (no last table), a refused link with the line under the field.
3. Settings over the live table, with the Developer row.
4. The dock paused, with "Go on" (F5).
5. The four notices over a page (F7).
6. Who's where on the road; People with only heard-of people; a picture that failed to load (E2).
7. Credits and licences.

## 9. Open questions

1. **The ChatGPT mark** (Stas, with OpenAI; does not block). The app signs in outside OpenAI's sign-in trial, so the mark ships only on their yes; the words-only button ships until then.
2. **The map legend** (Stas; does not block). It is always shown, as party-map §6.1 accepted. On the canvas Stas asked whether it can be hidden; the answer offered a legend that folds after the first look, and the thread closed with no pick. Keep as accepted, or fold?
3. **The table's paused lines** (`table:`, before PR 4). "Paused: AI players wait until /pause again.", "Only commands while paused; /pause goes on." and "Paused. Type /pause to go on." reach the seat as status lines. They need a seat wording with no command, or the seat must not get them. This is a small nat20-table change, not a design question; it is here so it is not lost.

## 10. Order

The design's PR list (§14) stands. This spec maps onto it: PR 1 (`table:`, plus open question 3) and PRs 2 and 3 carry §5.8; PR 4 carries §5.1 to §5.4 and §5.6; PR 5 to PR 8 carry §5.7; PR 9 carries §5.5. PR 5 waits on AGT-159, PR 6 on MAP-39's client half, PR 8 on MAP-40 PR 3.

## 11. Read by

**Vera** (the `vera` subagent, 2026-12-04) read the words of sign-in, the table link, Settings, the table's frame, the paused dock and the four notices, as a player meets them; no design text. Her full answer is quoted in the PR. What it changes and what it does not:

- **Changed here:** the paused dock. "Paused / Go on: Who paused it, me or the game? Why? Have I lost anything?" It now reads "Paused on the Mac." (F5). She has not read the changed line.
- **Her two stops, unchanged and outside this spec** (§3): "'Sign in with ChatGPT' is the only button and I don't have ChatGPT. I would close the app there." and "'Start the game on your Mac.': With what? [...] Will it ask me to open Terminal? If it does, I'm done."
- **Lines she stumbled on, left as they are** (the first is the design's, the next two are in `Words.swift` today; a change goes to Stas first):
  - "How much of your plan is left: How much of what? Is it minutes, words, money? Am I going to run out halfway through a chapter?" Her second read of this row; the first changed it from "How much is left".
  - "Another phone carries this table now.: Whose phone? Did someone take my game away from me? 'Carries' is a strange word for that."
  - "The table on the Mac is newer than this app.: Newer how? Do I update the phone app, the Mac one, or both?"
  - "Who's where next to Map: What is the difference?" She answered it herself on the first read, once she opened it (design §16).
- **Nothing dull; nothing made her smile.** "I read the yellow warning lines twice, because together they made it sound like this game could break in four different ways."

