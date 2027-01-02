# The picture book on the iPhone: product spec

- **Status:** Proposed, 2026-12-04. For Stas's review; no task rows until he accepts it.
- **What it is:** what each screen does, the states it can be in, and how we know it works. Pixels, type and colour stay in the design (`docs/picture-book-design.md`, nat20-app #13 at `606ab0b`) and the canvas (https://claude.ai/artifact/QdTgMytUhzNxjBbZvYmtXw). Where this file and the design differ on behaviour, this file wins and the design gets fixed; on looks, the design wins.
- **Then:** once Stas accepts this, the canvas is updated once, from §8.

## 1. Problem

The Fine Print app is a frame around the table's web page. Stas decided on 2026-12-03 and 2026-12-04 that the table on the iPhone is native SwiftUI: four pages (Story, Who's where, Map, People), with the screens before the table (sign-in, the table link, Settings) and a developer screen in the same style. Today the app has one system form for the link and the account, no settings, no credits, and a sign-in that can be skipped into a table that cannot move.

## 2. Goals

1. Stas plays *The Silent Mill* scenes 1 and 3 on his iPhone on the native table, with no WebView, and the screen never shows a line before the Narrator has told it.
2. The Swift screen equals the page's screen on every recorded moment: zero differences against the goldens nat20-table writes (design §4).
3. A signed-in player sits at the table with one tap and one scan of the code on the Mac; a returning player with one tap (Continue, or Last table). Nothing is typed or pasted.
4. Every player-facing line on these screens has been read by Vera, and none tells the player they typed it wrong or to type a command.
5. The WebView is deleted from the app after the first native scene (Stas, decision 4 in design §15).

## 3. Non-goals

| Not here | Why |
|---|---|
| The Mac layout | CON-39; `TableUI` is shared, the wide window is drawn there (design §13) |
| A list of tables to sit at | Needs a deployed table server; designed with it (Stas, 2026-12-04) |
| Dynamic Island, Live Activity, "Whose turn?" | No row until Stas asks (design §13) |
| Tap the plan to move; the chrome die | Needs a wire intent with a point; die is wireframe only (decision 5) |
| More settings: the die's look, language, text size | Six groups: the Narrator's voice was added on Stas's ask of 2026-12-17, which changes "three groups and no more" (2026-12-04), and "In the game" and "Sound" on his asks of 2026-12-28; text size, motion and language follow the phone |
| Pause, anywhere | No control, no command, no paused state (Stas, 2026-12-04: «Убираем паузу совсем она не нужна»). Session management, if it is ever needed, is its own task later; no row now |
| Tutorials and one-time hints | None in this design; the map legend is the map's legend, not a hint (P3) |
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
| Signed out | Sign in | A finished sign-in → Your stories, or New story (§5.3b) when there are none (a link from another app that was waiting asks its question first, A2) |
| Signed in, no table | Your stories; New story when there are none | Continue, a story, Begin, a scanned code or Last table → the table; New story → New story (§5.3b), whose "Scan a code from a Mac" → Table link; Sign out → Sign in |
| At a table | The four pages | Leave → Your stories, or New story when there are none; Sign out → stays at the table with the signed-out notice |

- **A1.** The table link is never shown while signed out. *Change from today*: the link and the account are on one form now.
- **A2.** A link opened from another app asks first ("Sit at this table?" with its line, as today). While signed out, the question waits and appears right after the sign-in. At another table, yes leaves that table.
- **A3.** A relaunched app that is signed in opens on Your stories (§5.3a), or on New story when the phone keeps none; it never sits down by itself.

### 5.2 Sign in

- **S1.** One action: "Sign in with ChatGPT". While it runs the button reads "Signing in…" and takes no second tap.
- **S2.** A sign-in that fails shows "The sign-in did not work. Try again." over the button. *Change from today:* a sign-in sheet the player closes is not a failure; the screen returns to its first state with no line.
- **S3.** The button carries OpenAI's mark only once OpenAI has said yes; this does not block the app (Stas, 2026-12-04). Until then it ships with the words alone. Either way the mark is never tinted or redrawn.
- **S4.** The line under the name says who plays the others and on whose plan, as design §9 has it. The page is the same title page as Table link (L1).

- **S5.** The sign-in also signs the player up at the lobby (nat20-table decision 0139): the app gives it the ID token, once, and keeps the account token the lobby answers with in the Keychain. The ChatGPT access and refresh tokens never leave the phone but for OpenAI. A lobby that does not answer does not stop the sign-in; the next "Begin" asks for it again.
- **S6.** A line on the page says what is kept: the name and email, and a record of the games with what the player types.

### 5.3 Table link

The game on the Mac shows its table link as a QR code, and the code holds the app's deep link (`fineprint://…`, the link format the app takes today). Stas, 2026-12-04, on the canvas: «Давай сделаем читалку QR кода с диплинк в приложение». *Change from the design:* the field, "Paste" and "Sit at the table" leave this screen.

- **L1.** The screen is the book's title page, laid out as a chapter page (design §7.6): a drawing, the name, a hairline and the line; the hairline's accent draws while the phone reaches the table. It holds the name, "Start the game on your Mac and scan the round code it shows.", one button "Scan the code", and "Last table" when there is one.
- **L2.** "Scan the code" opens the camera inside the app, with "Point the camera at your Mac's screen." and "Cancel". A code that holds a table link sits the player at that table at once: they pointed the camera at the code themselves, so A2's question is not asked. Any other code is passed over without a word, and the camera stays open: the player is never told they scanned the wrong thing.
- **L3.** The phone's own Camera app reads the same code and opens Fine Print through the deep link; that is a link from another app, so A2's question is asked.
- **L4.** The camera refused: the screen shows "Fine Print needs the camera to read the code on your Mac." with "Allow the camera", which opens the phone's Settings page for Fine Print. Nothing else changes.
- **L5.** "Last table: <Mac name>" appears only when there was a last table that is no story yet (the arrivals book, or a table that has not said where the hero is); the name has no `.local`. It sits the player at that table with no scan.
- **L6.** Pasting a link moves to the Developer screen (D3): the simulator has no camera, and a developer still needs it. No player meets a field for a link.
- **L7.** "Settings" opens Settings (§5.4).
- **L8.** On the Mac (a `table:` change): the game prints the code where it starts, as well as copying the link as it does today. The code carries the same link, tokens included, and lasts as long as the run.

### 5.3a Your stories

What the player comes back to (2026-12-29; nat20-table `docs/design/your-stories-design.md`, whose rules L1 to L12 hold here; canvas page "Lobby", board A). The phone writes the list down itself, from the table's own screen.

- **Y1.** The story played last is the page: the place's drawing, the story's name, "You are Torva, and you left off at the mill yard.", "Continue", and when it was played. The others are lines under it: the hero's face, the name, hero and place, when. A tap on a line opens that story.
- **Y2.** Only what the player's screen held is kept: name, hero, place, its drawing, the time. The link stays in the Keychain. A story that is over leaves the list when the player leaves its table, so an app closed in the middle of the ending finds it again; one that only stopped early, at the ChatGPT plan's limit say, stays, and so does one whose table goes on to the next adventure (F8). One the table can't open any more says so on a page of its own, whose button is "New story" (Y6). The arrivals book never comes on the list.
- **Y3.** After "Continue" the page stays, its hairline draws, and the table takes the screen once it has something to show. Until the table says something of its own, the dock says "Opening your story…" where "Not your turn yet" stands otherwise (nat20-table `docs/design/saves-design.md` §8).
- **Y4.** No answer in 10 s: "This story is on your Mac, which does not answer. Wake it, and the story goes on." with a quiet "Try again", since waking the Mac comes first. For a table that is open at home only: "… Wake it, and check that the phone is on the same Wi-Fi." The Mac's server answers that it does not know the table: "This story is no longer on your Mac, so it can't be continued." and no way to go on. It knows the table and did not open it: "Your story is safe, but it did not open. Give it a few minutes." and "Try again".
- **Y5.** "Take it off the list" stands under the first two, and in a line's long-press menu. It asks first, but for a story that is gone.
- **Y6.** "New story" opens New story (§5.3b), with a way back.

### 5.3b New story

Who the player is, and which story (nat20-table CON-80, `docs/design/your-stories-design.md` §5; canvas board "LobbyNew"). The stories and the player's own heroes come from the lobby.

- **N1.** Each story offers its own hero first, if it has one, then the heroes the player made, then "New hero". A hero who is in another story, or who can't begin this one, stands there dimmed and says why.
- **N2.** "Begin" opens a table of its own in the cloud and sits the player at it. With "New hero" the button reads "Make a hero" and opens the arrivals book; after it the player is back here with the new hero picked.
- **N3.** What can go wrong is one line over the button: no connection, too many people playing, a sign-in owed once more, an app that is out of date. The button then tries again.
- **N4.** A story in the cloud is kept in Your stories by the lobby's id; its link is never written down, since every opening has another. The lobby's list adds a story begun on another phone and takes away one deleted there. Deleting one asks first, for it is gone for good.
- **N5.** At a cloud table that no longer answers the app asks the lobby to open the story again, 5 seconds after the last try and up to a minute apart, and goes on at the new table. A visit to the arrivals book is not kept: when its table is gone, the player is back on New story, which says so.
- **N6.** The story is told in the language chosen in Settings, "As on the phone" by default: Russian when the phone's first language is Russian, else English. A story begun keeps its own.
- **N7.** The cloud takes every change of the game by itself, so the app says which wires it was built with, and the lobby opens the newest table it can talk to (nat20-table CON-167). When there is none, or a newer app played the story last, a line says that the app is out of date.

### 5.4 Settings

A sheet, from Table link and from the table's top right. Closed by "Done" or a swipe down. At the table, the table keeps playing under it.

| Group | Row | Does |
|---|---|---|
| ChatGPT | Signed in · "Playing on your ChatGPT plan." | Nothing; it is a statement |
| | How much of your plan is left | Opens chatgpt.com/settings/usage in a browser sheet over the app |
| | Sign out | Signs out at once, no confirmation (nothing is lost; A1 and the notice handle it) |
| Your stories (only with an account) | Language of new stories: As on the phone, English, Русский | N6 |
| | Delete my account | Asks first, then deletes the account at the lobby with its stories, heroes and records of games, and signs out; stories on a Mac stay. When the lobby does not answer, nothing is deleted and a line says so |
| Storyteller | Manner: Plain, Fireside, Appetite, Defence, Dare | "Plain" by default; the Narrator takes another one up at its next call (nat20-table AGT-184) |
| | ChatGPT model (added 2026-12-29 on Stas's word) | "The game's choice", the table's own, by default; below it the models the player's own sign-in lists, `GET /v1/models` with `visibility` "list". The list is kept on the phone, asked for at most once a day and again after a sign-in; the kept one shows at once. Another model tells from the next scene on; one the plan has lost gives way to the table's own. Hidden while signed out |
| Companions (added 2026-12-29 on Stas's word) | Thinking time: The game's choice, Short, Medium, Long | The table's own by default; how hard every AI player thinks (`low`, `medium`, `high`), from the next scene on. The suggested moves are never made slower (nat20-table CON-142) |
| Reading | Appearance: As on the phone, Light, Dark | Applies at once to every screen, the map's dark sheet included; kept across launches |
| | Vibrate when it is your turn | On by default; one light vibration when a question opens for the player, nothing on others' turns. Gives way to "Vibrate at big moments" below (design decision 59) |
| | Text speed: a slider with 120, 240, 360, 480 words a minute and "at once" | 360 by default; applies from the next word; a line under it is written at the chosen speed. Hidden under Reduce Motion and VoiceOver (from 2026-12-26, design decision 46) |
| In the game (added 2026-12-28, design §8.1, decisions 60 and 62) | Vibrate at big moments | On by default; one switch for five moments: a question opens for the player, the hero's own die stops, the hero loses Hit Points, the Mac's code is read, the arrivals book is signed. Nothing on buttons or others' turns |
| | Animation speed: a slider with slow, medium, fast and at once | "Fast" by default; one pace for the die and its tile, the health line, "End turn", the arrivals book and the field's arrow (design decision 62); applies from the next motion; a die under it turns at the chosen pace and stops on the same face each time. "At once" is the app as under Reduce Motion, where the row is hidden. It does not touch the story's words, which have "Text speed" |
| | Light up "End turn" in a fight | On by default; off, the button stays quiet all turn |
| Sound (added 2026-12-28, design §8.2, decisions 63 to 67) | Effects: a slider from 0 to 100 | 70 by default; the volume of every sound but the bass and the pen; at zero they are silent. Let go, it plays the chosen "Your turn" |
| | Your turn: Knock, Dice, Inkwell | "Knock" by default; a tap plays the sound and sets it from the next time |
| | It worked: Steel, Tankards, Coin | "Steel" by default; the same |
| | You feel better: Breath, Vials, Gulp | "Breath" by default; the same |
| | Music: a slider from 0 to 100 | 70 by default; the volume of the bass and of the Narrator's pen; at zero both are silent. Let go, it plays one low note |
| | The Narrator's pen | Off by default; on, the pen scratches once for each word the Narrator writes. Dimmed while "Music" is at zero |
| About | Version | Shows the version; seven taps turn developer mode on (§5.5) |
| | Credits and licences | A page with the SRD 5.2.1 attribution from nat20-table `NOTICE.md` word for word, Literata's OFL, the marks' ISC licence |
| | Developer | Only while developer mode is on |

- **T1.** Nothing else is in Settings. A new row is a new decision for Stas.

### 5.5 Developer mode

- **D1.** A state of the app: on in a debug build; in any build, on after seven taps on "Version" (the Developer row appears as the sign it took). Off by its own switch, the first row of the Developer screen.
- **D2.** While on: a "Developer" row in Settings, and a "Dev" capsule under "Settings" at the table that opens the Developer screen as a sheet at half height over the live table. While off: neither exists, and nothing at the table differs from a player's build.
- **D3.** Rows as design §7.6: the table (host, port, socket, wire version, hash match, run, and "Paste a link" with its "Sit at the table", L6), the seat (last `seq`, held lines, open ask, faults with their log), the relay (calls carried, last call's time, when the sign-in refreshes), the build (version and build number, commit, when built). Never a token.
- **D4.** "Record this table" records the seat's messages and the app's own actions in order, in the form the golden script replays; "Share the recording" hands the file to the system share sheet. English only; not Vera's.

### 5.6 The table's frame

- **F1.** Top: leave on the left, the place (or the fight's turn line) in the middle, "Settings" with its mark on the right. No pause control (Stas on the canvas, 2026-12-04: «Убираем паузу и вместо нее Dev или даже Settings»).
- **F2.** Leave returns to Your stories at once (Table link when the phone keeps none), no confirmation. The table on the Mac waits while no phone carries it; "Continue" brings the player back to the same moment (the screen is rebuilt from `seq` 0, only unsent typing is lost).
- **F3.** Bottom bar of four with words; the swipe runs Story, Who's where, Map, and People opens from the bar only. A dot on Map from the start of a game until the map is first opened, and on new ink; a dot on Story when a question opens while the player is elsewhere.
- **F4.** The dock follows the open question as design §7.1's table has it, moves first: the table's moves lead, each a whole line, and the player's own words go in the field under them. With no question open (the Narrator is telling, the others are on their turns) it folds to two lines on every page: the hero's health, and under it who is thinking. When a question opens it opens whole on Story, and the last line told stays in view above it; on Who's where (from 2026-12-23), Map and People it stays folded while a question or a card is open, its second line saying so, and a tap on that line returns to Story (Stas, 2026-12-04: the story gets about 60 pt more). On a fight turn each move is a line with a mark for its kind, its cost and its target, and "What else" and "End turn" are two quiet halves under the lines; while the player types, the table's moves fold away and return when the keyboard goes, and a card's choices and a reaction's answers stay (Stas, 2026-12-05; design §7.1). Send is a round arrow inside the field at its last line, there only when the field holds words; while the moves are folded the glass itself is the field (Stas, 2026-12-26; design §7.1).
  - *Added 2026-12-26 (design §7.1, decisions 49 to 53).* The hero's portrait stands beside an empty field, and a tap on it opens «Лист». With the first letter, or a suggested line, the field pushes it off and the arrow grows in the corner; the words never wait for the motion. At an open question out of a fight three suggested lines stand above the field, asked for while the story is still being written out; while they are late three bars hold their places, a glare crosses them for no more than 5 seconds, and the words fade in there; a tap puts one into the field and only the arrow sends it; they never overwrite the player's own words, never hold up the question, and with none by 15 seconds the rows close and nothing is said. The health line stands in a fight and while the hero is hurt, and not otherwise.
  - *Added 2026-12-05 (design §7.1, decisions 32 and 33).* On a fight turn whose action is spent, the dock opens with the told line "Your main move this turn is made. You still have time for something small." (the first sentence alone with no Bonus Action left) and lists no closed move; "What else" holds them under "Not now", each with the reason that is true of it. After the main move the dock's lines are only a strike still open at a foe and healing for a creature shown bloodied or down; with neither, the dock is the told line, "What else", "End turn" and the field. A healing line shows whom it is for with "unconscious" or the bloodied band word under the name, and what is left under the move's name. No sentence of the engine's reaches the player in either language.
  - *Added 2026-12-05 (design §7.2, decision 34).* When the table names a new place and something was told since the last one, the dock is one line, "Turn the page", and nothing from the new place on is shown until it is tapped; then the chapter page opens (P1). The first place of a game opens by itself. The phone carries the table's model calls all the while.
  - *Added 2026-12-23 (design §7.1, decision 37).* Every pick has its back button at the top left, beside its title; a two-step pick names the step it returns to. No place stands twice in a pick: a place walking reaches is one line that walks, and one only a Dash reaches is one line that runs, with "running: no strike this turn".
  - *Added 2026-12-25 (design §7.1 and §7.2, decisions 38 to 40).* The dock's first line, on every page, is the hero's health: the name, a heart, the bar and "17 of 20"; a tap on it opens the sheet, and no portrait of the hero stands in the dock. The bar and the heart are green above half of the hero's Hit Points and red at half or fewer, where the table says "bloodied". The line folds away with the moves while the player types. With no question open the line under it shows the Narrator's quill and every companion's face, a ring on each one thinking at that moment, and "Not your turn yet". The story opens a waiting row only for the one whose line is coming.
  - *Added 2026-12-25 (design §7.1 and §7.2, decisions 41 and 42).* While a told line he has not seen waits under the dock, the dock is the health line and "Read on", whatever else is open; a tap shows the next page. A question opens the dock whole only where it covers nothing unread; where it would, the line is "Your turn" and a tap opens it. When a fight starts the line is "Into the fight", and nothing of the fight is shown until it is tapped.
  - *Added 2026-12-28 (design §8.1, decisions 54, 56 and 57).* Every button answers the finger as it lands. A change of the hero's Hit Points shows after the last word told: the lost part of the bar stays for half a second, then drains. "End turn" fills with the accent once the main move is made and the dock has no line to offer, and the told line is then "Your main move this turn is made." alone.
  - *Added 2026-12-28 (design §8.2, decisions 63 to 67).* The table makes sounds at eight moments: a new chapter, the turn coming to the player, the hero's own die, its success, its miss, Hit Points lost, Hit Points back, and the arrivals book signed. Each comes with what the screen shows at that moment and never before it; no sound says a thing the screen does not. Buttons and others' turns are silent, and nothing plays under the Narrator's words but his pen, which is off until the player turns it on. The phone's silent switch silences all of it, and the player's own music goes on.
- **F5.** No pause. The app sends no `pause` and draws no paused state, and the table drops its pause (§5.8, R5). A locked or backgrounded phone still makes the table wait, because the relay waits for it (CON-36); that is not the pause and shows nothing new.
- **F6.** The phone takes no typed commands. What the field holds is the player's words, and no line on the phone asks the player to type a command.
- **F7.** Notices over the table, as today: no connection, signed out (with "Sign in with ChatGPT"), another phone took the seat, the table is newer than the app. The screen beneath stays readable and nothing on it moves until the notice clears.
- **F8. One adventure after another** (nat20-table CON-155 and CON-156; its `docs/design/prologue-party-and-handoff-design.md` §10, decision 3 b, Stas's card of 2026-12-28). When the table's `end` names the adventure that follows at the same table (`then`), the game is not over and the phone shows no end: the table's last line is not written on the page, and once the reader has the last word the dock offers "Turn the page", as it does before a new place. That turns to a page with the next adventure's title under the quill and "Turn the page" at its foot; a tap anywhere on the page does the same, and leave stands at the top left. The tap opens the table again by the link the phone has: the hairline draws, and the next adventure takes the screen once it has something to show, first the level the hero earned and did not take, when one is owed. Leaving on that page loses nothing: the story stays on Your stories and "Continue" opens the next adventure. A table that does not answer leaves the player on Your stories, under Y4's line. Until the reader turns that page the phone does not connect again, so the story they are reading never changes under their eyes: not when the app comes back to the front either, and no "no table" notice is put over the last page while it waits. On the sheet, the map and the other pages the dock says "Turn the page" too, where an ended game has the table's closing line. Leaving while the next adventure is on its way calls it off, so it does not open over Your stories; an `end` with no `then` that comes after takes it back, and is the end as before. The card had the title and nothing else on that page; the button is there because Vera took the bare page for loading (§11).

### 5.7 The four pages

- **P1. Story.** One row per kind of line (design §7.2). A new place turns the page: its drawing, its name and its line of description hold the page until its pictures are in, for at least half a second and at most a second and a half, and then the scene appears at once, opened by its picture, or by its title page when there is none (design §7.2). A line someone speaks has their face beside it, one size for everyone. Names open the person's card; "Roll no. 11" opens what was rolled and by whom. The die shows the player's own roll once per roll, with the engine's number.
  - *Changed 2026-12-05 (design §7.2, decision 35).* A told line that had rolls shows one quiet line under it, "what was rolled", in place of a "Roll no." token per roll; it opens what was rolled and by whom for every roll of that line, each named "Roll no. 11".
  - *Added 2026-12-25 (design §7.2, decisions 41 and 42).* New lines never move the first unread line off the page: the story follows them until that line stands at the top and then waits for a tap or a scroll. Before every fight the story shows "Against you": the foes by the place they stand at, and who goes first.
  - *Added 2026-12-26 (design §7.2, decision 46).* The story is written out word by word at the speed set in Settings, a paragraph at a time: the page glides to it once, and the next one waits for the last word. A tap on the story finishes the paragraph. Nothing the player can do opens before the last word. What was told before the phone caught up, or while another page was open, stands whole, and so does everything under Reduce Motion or VoiceOver.
  - *Added 2026-12-28 (design §8.1, decisions 55 and 61).* The die is a wireframe d20 that turns for 0.4 s at the speed the app is set to (0.8 s at "medium") and stops on the engine's number; a tap stops it at once. Its glass tile rises out of the dock as the die begins to turn; a second after it stops, both melt where they stand. The hero's own line comes up when it has stopped.
- **P2. Who's where.** The place as a small model when the table sends one, from the side or from above by a button (`who-is-where-design.md`, rules W1 to W11); else its painted plan when there is one, else the table's layout; tokens with "you" on the player. On the player's turn the reach shows with "You can get here this turn"; moving is still chosen in the dock: on a fight turn "Go" asks what for (at a foe, beside a friend, behind something, somewhere else, step back safely, to a way out), then where, one line a place with its reach (design §7.1, decision 37). On the road: the leg and the watch, and a link to Map.
- **P3. Map.** MAP-40 PR 4 (party-map design §6, §10.9), with one change to its §6.1 (Stas, 2026-12-04): the legend folds after the first look. The first time the map opens in a game, the legend is open at the sheet's foot; every later time it is folded into a small "Legend" button at the bottom edge. A tap on the button opens it; a tap on the legend folds it again. "New ink on the map." in the story, with "Show", opens the map at that note.
- **P4. People.** Grouped as the table groups them today. A face only once met: a person only heard of gets an initial in a dashed ring. The card shows what the table recorded, never more. The hero's health line in the dock opens the sheet (from 2026-12-25; before that, the portrait).

### 5.8 The screen is built on the phone

- **R1.** One pure Swift function builds the screen from the seat's messages and the app's own three actions (answered, roll shown, seat taken); no view changes it.
- **R2.** Never ahead of the telling: another creature's engine line, a death and a map line appear only after the narration that covers them.
- **R2a.** Never stuck behind a telling that did not come: held engine lines are shown when the table says the narration failed (`unnarrated`) and when it asks the player, as the page releases them today.
- **R2b.** A fight starts on the reader's tap: from the message that starts it on, no message changes the screen until then. They are kept in their order and applied at the tap; the table and the model calls it asks of the phone do not wait. A new run, or the table replaced, lets them go.
- **R3.** An unknown event kind is skipped. A known kind that fails to decode or apply stops the screen where it was, shows the version notice, keeps the last good `seq` and logs the fault.
- **R4.** No random number and no roll result anywhere in the app (Rule 4); the screen holds only what the table sent this seat (Rule 3).
- **R5.** The table drops its pause before the goldens are written: the seat wire's `pause` command, the `paused` prompt and the page's paused dock, the three status lines that say "/pause", and the terminal's `/pause` (one `table:` PR). The `hello` hash changes with it, and the Swift reducer has no paused form. The relay's wait for a locked phone (CON-36) is untouched.

### 5.9 Everywhere

- **E1.** Light and dark, English and Russian, default and largest Dynamic Type, Reduce Motion (fades only, no parallax, no map draw-in). VoiceOver: not yet (Stas, 2026-12-05, §9 row 12). Controls keep their labels, but a game played by ear is neither designed nor checked; the rule it will start from stays: the speaker first, and no new line read over the player's choice.
- **E2.** A picture, plan or portrait that fails to load shows its description line, the title page or the name alone; never an empty frame. A chapter page whose drawing fails to load holds without it.

### 5.10 Later (P2, built so as not to block them)

The Mac's wide window; the table list once a table server is deployed; the Live Activity.

## 6. How we know

| Goal or row | Measure | Target | Lowest layer |
|---|---|---|---|
| Goal 2, R1 | Swift screens against the goldens (Mill s1, s3, a road card, the come-back moments of design §12) | 0 differences | test, no model (SwiftPM) |
| Goal 1, R2 | Each held line, death and map line, cut at the message before its narration | 0 shown early | test, no model |
| R2a | A recording of each release (`unnarrated`, the next question) | held lines shown | test, no model |
| R2b | The Mill's yard, cut at every message after `combat_started`: the screen is the one of the stop; after the tap it is the golden's | 0 differences | test, no model |
| F4, P1 (the page waits) | Which line stands at the top and what the dock says, for rows of given heights: a page that fills, a tap, a hand scroll, a line taller than the page, a question that fits and one that does not | all pass | test, no model; one UI test on the simulator |
| P1 (the pen) | Which row is written and when each word starts, on the test's own clock: the next row waits, a tap finishes one, a line that grows or is taken back, a new speed, what lands whole; the dock before and after the last word | all pass | test, no model; three UI tests on the simulator (the page, a story that comes all at once, the slider) |
| F4 (the dock out of a fight) | When the health line stands, what stands at the field's right, what the rows show (ready, late, failed, the player typing first), what a tapped line does to an empty field, to an unchanged suggestion and to the player's own words, a late or failed call, lines that would cover unread text | all pass | test, no model; one UI test on the simulator |
| F4 (the suggestions themselves) | One Mill scene with suggestions on: the lines come within 5 s at p95, how often they are ready when the dock opens is reported, and they name nothing the player was not told | both hold | a live run smaller than the exit run |
| R3 | Recorded messages decode; unknown kind skipped; bad known kind stops at the version notice | all pass | test, no model |
| A1 to A3, S1, S2, L2 to L6, F2, F4, P3, D2 | The entry states, a closed sign-in sheet, a table code and another code fed to the scanner, a deep link from outside, the camera refused, leave and return, the dock folded with no question and whole when one opens, the legend open on the first look and folded after, developer mode on and off | all pass | UI test on the simulator (scans injected) |
| Y1 to Y6 | What the shelf keeps from recorded and written screens, a Keychain and a disk that refuse, nothing of the link in a file; then two stories, no answer, a closed table, one that did not open, one that can't be opened any more, an ended one and a phone put away, on the simulator | all pass | test, no model |
| F8 | A recorded seat that ends with `then` (the table's `contract/seat/stories-tape.jsonl`): no end row, the dock's page turn, the story kept on the shelf; the seat's socket not opened again until the page is turned, and opened again as before after an `end` that takes it back; the title page and the next run's first page on the simulator | all pass | test, no model; three UI tests on the simulator (the page leads into the next run, also after the app went to the back and came again; leaving on it keeps the way on; a next adventure that does not open is said on Your stories); that no end shows between the two on the phone is a person (Stas) |
| L2, L8 | Stas scans the code the game prints on his Mac with his iPhone and sits | done | a person |
| F5, R5 | No `pause` anywhere in the app, the seat wire, the page or the loop; a recording with a locked phone still resumes the same turn | none left; passes | test, no model (both repos) |
| Goal 3 | Taps from Table link to the table with a code in view; from launch to the last table | 1 and a scan; 1 | UI test on the simulator |
| E1 | Simulator tour pictures of every page and state in §8, both themes and languages | reviewed | a person |
| Goal 4 | Vera reads the lines of §7 | no stop of her own on these screens' words; her two known stops are outside (§3) | Vera, then a person |
| Goal 1 | Stas plays Mill s1 and s3 on his iPhone with developer mode on; the Developer screen shows 0 faults at the end | done | a person |
| Goal 5 | The WebView, its switch and `TableScreen`'s page path are gone from the app | after the first native scene | the PR that deletes them |

## 7. Words

New since Vera's last read, or never read by her: "Start the game on your Mac and scan the round code it shows.", "Scan the code", "Point the camera at your Mac's screen.", "Cancel", "Fine Print needs the camera to read the code on your Mac.", "Allow the camera", "Settings", "Done", "Legend", "How much of your plan is left", "Vibrate when it is your turn", "Version", "Credits and licences", "Last table: stas-air". She read them with this spec (§11); the first line and the camera's line changed after her read. Changed: the field reads "Or say your own" on every open question, not the table's "What do you do?" (F4, moves first). Gone from the player's screens: "Link to the table", "Paste", "That is not a link to a table. Copy it again on the Mac." The party-map design's legend lines are unchanged; only where they stand changes. Everything else is in `Words.swift`, the table's `UI_WORDS`, or the party-map design §6.3, and is unchanged. The Russian lines come with the PR that adds them and go to Vera again.

## 8. What the canvas owes, once this is accepted

The canvas draws each screen in one state. Drawn once, after acceptance, light and dark:

1. Sign in: signing in, and the failure line. The button with words alone (S3).
2. Table link redrawn for the code (L1), first visit and with a last table; the camera with its line; the camera refused (L4).
3. Settings over the live table, with the Developer row.
4. Map with the legend folded into "Legend" (P3).
5. The four notices over a page (F7).
6. Who's where on the road; People with only heard-of people; a picture that failed to load (E2).
7. Credits and licences.
8. The dock folded to one line with no question open, on Story (F4).

The design owes the same pass: §7.1's dock table gains a row with no question (folded, F4) and loses its paused row, with the line that the wire's `pause` and the paused state stay; §7.6's "where the page had pause"; and §7.4's legend.

## 9. Decided (Stas, 2026-12-04)

| # | Question | Decided |
|---|---|---|
| 1 | Does the ChatGPT mark waiting on OpenAI block the app? | No. The words-only button ships until OpenAI says yes (S3) |
| 2 | The map legend: always shown, or folded after the first look? | Folded after the first look (P3). Amends the accepted party-map design §6.1 in nat20-table; that line and MAP-40's row change when the rows are written |
| 3 | The table's paused lines ask for `/pause`, which the phone cannot type | Pause goes entirely: «Убираем паузу совсем она не нужна, делаем потом менеджмент сессий если понадобится отдельной задачей» (F5, R5) |
| 4 | Keep the Table link screen, or move it into Settings? | Keep it, with a QR code from the Mac in place of pasting: «игра на Mac показывает QR-код. Да!», then «Давай сделаем читалку QR кода с диплинк в приложение» (§5.3) |
| 5 | What the dock shows with no question open (the 14 Pro Max board) | One line, the portrait with its health; whole when a question opens: «Согласен добавь F4» (F4; since 2026-12-25 the hero's health line and who is thinking) |
| 6 | The dock's layout with a question open, from four drawn on the canvas | Moves first: «"C" Moves first - хорошо» (F4, design §7.1). Its other states as drawn, but for one: «Мне нравится C все кроме reaction там бы красить рекомендуемое действие», so in a reaction the offered answer is filled with the accent and "no" stays quiet (design §7.1) |
| 7 | The fight turn's dock, from three drawn on the canvas's Fight dock page (2026-12-05) | Lines with a mark; the moves fold while the player types; "End turn" a quiet half beside "What else": «1. F 2. да 3. да» (F4, design §7.1 and §15 rows 17 to 19) |
| 8 | Glass on the bars, and how a new place opens (2026-12-05, the canvas's Glass and Scene opening pages) | Clear glass (built as regular glass after the phone, app #41) and no washes under the story; a new place turns the page, with its drawing from the party's map or a new one in the Dead Man's hand: «по L понял давай его», «1 + 3» (P1, design §7.2, §8, rows 20 to 29) |
| 9 | Table link and Sign in, to match the chapter page (2026-12-05, from three drawn on the canvas's Scene opening page) | The book's title page in the chapter page's layout, the company's quill over the name, the button at the foot: T2, picked on the card (L1, S4, design §7.6 and §15 row 31) |
| 10 | After a first-time player's first fight (2026-12-05): the line about spent moves, when quick moves show, a new place that came too fast, the "Roll no." marks | One told line with no list; healing only for someone hurt; the reader turns the page; the rolls folded into "what was rolled": «Все да» (F4, P1, design §7.1, §7.2 and §15 rows 32 to 35) |
| 11 | How the Russian words address the player (2026-12-05) | «Ты» in every line the player reads, the table's and the app's: «Везде ты, прочь условности» (design §9 and §15 row 36) |
| 12 | VoiceOver as a promise of E1, which nobody checked (Lev's triage of the open phone UI items, 2026-12-05) | Not yet: «ок по всем». Large type stays and is checked by pictures in the PR that changes a dock; play by ear gets its own design when a player needs it |
| 13 | A fight round told faster than he reads (2026-12-25) | The page waits for the reader, and a stop before every fight: «1 и 5 сейчас»; the fight on the plan comes with the rework of Who's where before v1 (F4, P1, R2b, design §15 rows 41 to 43) |
| 14 | How the text comes (2026-12-26) | Word by word as the table streams it, with a smooth page: «Сначала стриминг и вывод по словам через него и плавный скрол, без иконки пера»; 360 words a minute and a slider in Settings (P1, §5.4, design §15 row 46) |
| 15 | Where Send stands while the player types (2026-12-26) | A round arrow inside the field, at its last line, and the glass is the field (F4, design §15 row 48) |
| 16 | The dock out of a fight (2026-12-26) | Three suggested lines always in sight, which fill the field and never send; the hero's portrait beside the empty field, pushed off as Telegram's microphone is: «Портрет рядом»; bars with a glare while the lines are late: «Полоски с бликом»; the health line only in a fight or while the hero is hurt (F4, design §15 rows 49 to 53) |
No question is open.

## 10. Order

The design's PR list (§14) stands, with two `table:` PRs before its PR 1: the pause leaves the table (R5), and the game prints the table's code on the Mac (L8; a QR library under a permissive licence, Rule 7). This spec maps onto the list: PR 1 (`table:`) and PRs 2 and 3 carry §5.8; PR 4 carries §5.1 to §5.4 and §5.6; PR 5 to PR 8 carry §5.7; PR 9 carries §5.5. PR 5 waits on AGT-159, PR 6 on MAP-39's client half, PR 8 on MAP-40 PR 3.

## 11. Read by

**Vera** (the `vera` subagent, 2026-12-04) read the words of sign-in, the table link, Settings, the table's frame, the paused dock and the four notices, as a player meets them; no design text. Then the map with its legend folding. Both answers are quoted in the PR. What it changes and what it does not:

- **Gone with the pause:** the paused dock she asked about ("Paused / Go on: Who paused it, me or the game? Why? Have I lost anything?"). Stas removed the pause entirely (§9).
- **The folded legend** (a second read, the same day): she understood it at once ("I tap the strip, it shrinks to a button called 'Legend', and I can open it again whenever I like"). "Legend" made her wonder for a moment whether it meant a story, "Not for long." What made her smile: "the idea of our own handwriting going onto a dead man's map, and watching the new note being written in while I look."
- **Her two stops, unchanged and outside this spec** (§3): "'Sign in with ChatGPT' is the only button and I don't have ChatGPT. I would close the app there." and "'Start the game on your Mac.': With what? [...] Will it ask me to open Terminal? If it does, I'm done."
- **Scanning the code** (a third read, the same day): no stop on the screen itself ("There's only one button and I know why I'm pressing it"). "It shows a code" first read as a number to type, so the line then said "square code"; since 2026-12-26 the Mac's code is round and the line says "round code" (Vera: "the codes I know are square … Once I saw the disc of dots on the Mac, I would understand."); "code" four times in a few screens, so the camera's line now says "your Mac's screen". "Last table": "If I tap it, does it reconnect without the code? It doesn't say." It does (L5); the word stays. Her stop at "Start the game on your Mac" stands, as before.
- **The dock, moves first** (a fourth read, the same day): she chose at once and stayed a player ("Not yet. At the cart I was still choosing"). Three asks, none a stop: "'Or say your own'. Say it how, out loud? [...] Then I understood it means type."; "'What else'. What else what? [...] It is drawn fainter, so I thought it might be a menu and not a line of speech", with the risk "I would stop trusting the buttons"; and the green bar under the portrait, alone while the Narrator tells: "Is it health? Time? Is it loading? [...] I watched it to see if it would move." "What else" is already a tone-guide line (design §15); the bar goes to the design. What made her smile: "Its driver sits on the bank and does not get up."
- **Lines she stumbled on, left as they are** (the first is the design's, the next two are in `Words.swift` today; a change goes to Stas first):
  - "How much of your plan is left: How much of what? Is it minutes, words, money? Am I going to run out halfway through a chapter?" Her second read of this row; the first changed it from "How much is left".
  - "Another phone carries this table now.: Whose phone? Did someone take my game away from me? 'Carries' is a strange word for that."
  - "The table on the Mac is newer than this app.: Newer how? Do I update the phone app, the Mac one, or both?"
  - "Who's where next to Map: What is the difference?" She answered it herself on the first read, once she opened it (design §16).
- **Nothing dull; nothing made her smile.** "I read the yellow warning lines twice, because together they made it sound like this game could break in four different ways."
- **The page between two adventures** (F8; the `vera` subagent, 2026-12-30). She was given the last lines of a story with "Turn the page" under them, then a page with the quill, "The Silent Mill", a thin line and a back arrow, and nothing else. She pressed "Turn the page" "without thinking, because that is what one does with a page", and stopped on the bare title: "Is it loading, or is it waiting for me?"; she waited, swiped, tapped, pulled the page up, and left the arrow for last ("I think it takes me out, and I don't know whether my hour is kept"). "There I am not even a passenger, I am standing on the platform." And: "I did turn it. Must I turn it again? There is no such button now." So the page has that button at its foot, in the table's own words, and a tap anywhere does the same. Not read by her again with the button.
