# The picture book in SwiftUI: system design

Status: **Decided by Stas on 2026-12-04** on the seven questions of §15; this revision follows his picks, and the first of them (the phone makes the screen) changed §4, §5, §6, §10, §11, §12 and §14. Merging the PR accepts the text. No task rows exist yet. §7.6 (sign-in, the table link, settings, the developer screen) was added on 2026-12-04 at Stas's ask; he answered its four questions the same day, and the section follows his answers.

Prototype of the screens: https://claude.ai/artifact/QdTgMytUhzNxjBbZvYmtXw (phone, light and dark).

## 1. Summary

Today the Fine Print app is a frame around the table's web page: `TableScreen.swift` opens the page in one `WebView`, and the page holds the seat wire, the reducer and every pixel of the game. Stas decided on 2026-12-03 that the party map's first client is native SwiftUI (decision 0106), and asked for the other screens of the picture book to be designed in SwiftUI as well.

This design makes the whole table native, four pages a thumb can reach:

| Page | Mark | What it is |
|---|---|---|
| Story / «Рассказ» | `book-open` | The telling, with a painted opener for each new place, a drop cap, each speaker's face, and the dock where the player answers |
| Who's where / «Где все» | `land-plot` | The surveyor's plan of the place with everyone on it |
| Map / «Карта» | `map` | The party's map: the Dead Man's pencil and the company's ink (decision 0106, MAP-40) |
| People / «Люди» | `users` | Everyone the company has met or heard of, with portraits |

It needed **one new architecture decision** (§4): who turns table events into a screen. Stas chose the phone: the page's reducer is ported to Swift, and the seat wire stays as it is. Everything else here applies decisions already taken.

It adds **no new game mechanic, no engine contract change and no new sentence for the player** beyond the lines already accepted in the registries and party-map designs.

## 2. What is already decided, and what this adds

| Decided | Where |
|---|---|
| Variant 4a: the table server runs on Stas's Mac, the phone signs in and relays model calls | table decision 0105, `docs/system-design.md` |
| Literata for the Narrator, the system font for the table, the drop cap in the text's face, Lucide marks with a word, "Roll no. 11" | table decision 0098 |
| Place records with pictures and plans, people with portraits, the opener rules, `SeatPlace` | `registries-and-picture-book-design.md` (accepted), decisions 0101, 0107 |
| The party map: baked sheet and baked pieces shown by id, told-through mark, dark sheet, native SwiftUI client, `map` for «Карта» and `land-plot` for «Где все», «Лист» on the hero's portrait (since 2026-12-25 on the dock's health line, decision 39) | `party-map-design.md` (accepted), decision 0106 |
| Tokens, type scale, radii, 16 marks, three voices | design system «Fine Print» v19 |
| Mobile first: the exit run is on the iPhone, the Mac is the second target | Stas, 2026-11-28 |

What this document adds:

1. Who makes the screen, and what that asks of the wire and of the tests (§4, §5).
2. How the app is built: modules, state, art, fonts (§6).
3. The four pages and the dock as SwiftUI screens, light and dark (§7).
4. One navigation proposal that differs from today's page: a bottom bar with all four pages (§7.1).
5. Exit rows with the lowest layer that tests each (§12).

What it reverses, so that it is not done quietly: the one-time swipe hint and the page dots (registries design §6.4 and §9.4, party-map exit row 5) give way to the worded bar; a person only heard of loses the face they get today (§7.5, decision 6); and decision 0093's line that Swift holds no game rule no longer holds, since the display rules now live in Swift (§4). That last one needs a decision record in nat20-table, a `table:` PR of its own.

## 3. Earlier work this builds on

**The October design system** ("Nat20 SwiftUI design system", 2026-10-30, https://claude.ai/artifact/78zLwdKabKmkyN7gSkioR9, copy in `/mnt/project-files/demo/swiftui-design-system/`) drew four screens (Lobby, Table, Combat turn, Character sheet) before the game had a name, a typeface or pictures. It is the first SwiftUI design of this table and this document is its successor.

| Carried over | Superseded, and by what |
|---|---|
| The story is content, glass is for controls: narration never sits on glass | New York serif → Literata (0098) |
| One accent, for "this needs you now" | SF Symbols → 16 Lucide marks, each with a word (0098) |
| Never colour alone: every state has a word | Engine lines in mono, kept English → the engine's fine print in the serif, in the table's language |
| The screen never knows more than the player | "No dice animation" → the die shows the engine's roll and nothing else |
| One component per kind of line, switched over an enum, so a new kind without a view fails the build | Mac first → iPhone first (Stas, 11-28) |
| Composer states per kind of prompt (§7.1 keeps the table) | Three tabs «Стол / Персонаж / Журнал» → the four pages; the sheet opens from the dock, by the hero's portrait or the health line (§7.1) |
| System Liquid Glass (`glassEffect`, `GlassEffectContainer`) for bars and the composer | Speech in chat bubbles → book rows with a face and a name |
| Accessibility rules: Dynamic Type, speaker first in VoiceOver, new lines not read over the player's choice | Ember and parchment → the Fine Print tokens |
| The sheet must arrive as data, not text | Views switched straight over `TableEvent` → views draw a `Screen` that a Swift reducer builds from the events (§4) |

**The Glass Table iPhone prototype** (2026-11-21, https://claude.ai/artifact/DXFXHd5L8fhemaAFan1zSF) read Apple's guidelines for Liquid Glass and drew the phone in HTML. This design takes its frame as it stands: a tab bar of four with a word under each mark, the dock as the tab bar's attached accessory, glass only on the title, the dock and the bar, sheets and never popovers (the moves sheet at the medium detent), the card with its votes in the dock, the roll stage as a full-screen cover that fades under Reduce Motion. One tab changes: «Лист» moved to the hero's portrait on 2026-11-28, and «Карта» takes its place. The locked-phone drawings (Dynamic Island, Live Activity, the "Whose turn?" snippet) need native code and are now possible; they are out of scope here and named in §13.

**The picture-book prototype** (v6, https://claude.ai/artifact/8mAsZEZfHCFXtt4eUQPebd) fixed the look of the opener, the drop cap, the title capsule and the swipe: the next page slides over as the nearer layer while the story moves at a third of the speed and darkens, and Reduce Motion cross-fades (Stas, 2026-11-24). **The old shell** in `nat20-table/shell/` drew native controls from the page's chrome state; CON-38 removes it. Nothing is copied from it; one lesson is kept: what hurt was two renderers (page and shell) sharing one screen, so the native table draws all of it.

## 4. The decision: who makes the screen

The page's reducer (`game/src/page/reduce.ts`, 618 lines) is not layout. It is display rules: it holds other creatures' engine lines until the Narrator has told them, shows nobody dead before the story says so, puts the player's own roll on the stage first, places rolls inside sentences, opens a chapter when the place changes, and marks names. A native table needs those rules to run somewhere.

| | A. The phone makes the screen (**decided**) | B. The table makes the screen (was recommended) |
|---|---|---|
| How | Port the reducer to Swift. Seat wire v1 unchanged | The table runs the reducer it has and sends `screen` frames. Swift draws them |
| Display rules | Two copies (TypeScript and Swift) for the port only, checked against each other on shared recordings; then the page is frozen and a new rule is written once, in Swift (§15, row 15) | One copy, where its tests already are |
| New code | The reducer in Swift (618 lines of TypeScript today) and the rules that live in `page/chrome.ts` and `page/app.ts`: dock state, the lens, label placement, sheet parsing | `screenOf` and those rules moved behind the seat. Moved, not rewritten |
| Tests with no model | SwiftPM, on the macOS runner or the Mac | TypeScript on Linux, as today |
| "Swift holds no game rule" (0093) | Superseded: the telling order becomes Swift | Kept |
| Never ahead of the telling | A rule in the client, held by a test | Structural: a held line never leaves the Mac |
| Version skew | v1's hash skips event bodies, so an old app can skew silently | Every older app is refused until updated |
| If the agent loop moves to the device ("4b") | Already there | A Swift reducer is written then |

**Decided: A** (Stas, 2026-12-04, on questions 1 and 2 of §15). `Screen` stays the seam: SwiftUI views take a `Screen` value and nothing else, and one pure function builds it from seat messages, whether those arrive over the socket, as now, or from a loop on the device later.

**What A asks, so that the second copy of the rules does not drift:**

- **The page's screen is the oracle for the port, all of it.** nat20-table gets a script that replays recorded seat traffic (the table's messages and the page's own actions, §5) and writes after each step the whole `Screen` of §5 as a golden file: `reduce`, then `chromeOf`, then the lens, the label placement and the sheet parsing. Those last three live inside the React file `page/app.ts` today, so PR 1 first moves them into a pure module that the page and the script share; a golden written from `reduce` alone would leave the dock, the lens, the labels and the sheet in Swift checked by nobody. nat20-app carries the files with the table commit they came from, and the Swift reducer must build the same screens from the same recordings (§12). Until PR 3 is green, a table PR that touches `page/reduce.ts`, `page/chrome.ts`, that module or the seat's events regenerates them.
- **After the port Swift leads, and the page is frozen** (Stas, 2026-12-04; §15, row 15). The goldens stay as a regression suite for the ported rules. `page/reduce.ts`, `page/chrome.ts` and that module take no new feature; the browser seat (`--seat web`) keeps what it draws today. Each new screen feature (the opener, the map) is written once, in Swift: a `table:` PR sends the data and adds a recording that shows it, an `app:` PR builds it, and its check is Swift's own tests on that recording. There is no second copy to compare with; that is the price of writing each rule once. How it runs: `docs/picture-book-system-design.md` §6.3.
- **The telling order is a tested rule, not structure.** The cases are named in §12: a held engine line, a death not yet told, a map line not yet told.
- **The hash should cover event bodies.** Today `hello`'s hash is taken over the message schema, in which an event is any object with a `kind` (`seat-wire/messages.ts`), so a changed event body passes the check. PR 1 extends the hash; until then the goldens are the only guard.
- **0093 is superseded in part.** It chose a shell over the page and kept game rules out of Swift; this takes its option C for the table. The record is a `table:` PR of its own, and CLAUDE.md's Architecture paragraph follows it.
- **4b is not decided here.** Decision 0105 rejected the agent loop on each device. Stas chose the port on question 2 as well, which makes the reducer ready for it; moving the loop is its own design and its own decision.

## 5. The wire and the screen

**The seat wire stays v1.** The app speaks it as the page does:

- from the table: `hello {wire, hash, run, language, handle, title, names}`, `event {seq, event}`, `ask {id, prompt}`, `busy`, `preview`, `suggest`, `unnarrated`, `answering`, `refused`;
- to the table: `intent {id, intent}`, `resume {seq}`, `command`;
- on connect and after a dropped socket: `resume` with the last `seq` seen; `seq` 0 is the whole run;
- a `hello` whose hash the app was not built with is refused with the existing line; a close with code 4001 (another window took the seat) is not retried.

The Swift types for messages, events and prompts are written by hand as `Codable` enums and checked against the recordings: every recorded message must decode, and an unknown event kind is skipped, as the wire's rule for clients says. A known kind that fails to decode or to apply is not skipped: the app stops there and keeps the last `seq` that applied (§11).

**What the table still owes the wire**, all additive: `SeatPlace` with `id` and `time` and the picture pick (AGT-159), the seat's `map` (MAP-40 PR 3), `frame_ft` on plan records and its carrier on `SeatPlace` (below, §7.3), a way for the app to fetch art, and what an opener is drawn from.

**What an opener is drawn from.** AGT-159 as written sends `SeatPlace {id, name, plate?, plan?, time}` and gives the picked picture's `shows` to the Narrator alone; the page was to read the rest from the place records its build copies. The app has no place records, so the wire carries them: `SeatPlace` gains `look?` and, with `plate`, the picked picture's `focus` and `shows`; `SeatCard` gains `focus` and `shows` with its `plate`. All in the run's language. Each is seat-visible already in the registries design (§4.2: `look` for all; a picture with its `shows`), and `focus` and `shows` travel only with a `plate`, so AGT-159's test "no `plate` before the opening is told" covers them. This is new in this design and is added to AGT-159 when the rows are written (§14).

**What a plan is placed by.** `SeatPlace.plan` is a key and nothing more, and a picture's bytes carry no feet. So `SeatPlace` gains `plan_frame_ft?`, sent only with `plan`: the rectangle in feet that the painted plan covers, `{x, y, w, h}`, read from the plan record's `frame_ft`. The app maps a token's feet and the reach ring onto the picture with it. It says nothing the painted plan does not show, so it is seat-visible with the plan; its line in the visibility table is written with the row (PR 6).

**Art.** Pictures, plans, portraits and map pieces are files the table serves at `GET /art/…` behind the seat's token; the app caches them. The route serves a file only if that seat's data has named it: a map piece once its line is told (MAP-40 row 1), a portrait once the person is met. So the gate is the table's, and a guessed URL gets nothing from this route.

The gate covers this route and not the page. Today the same listener hands out the page's files with no token, with every portrait inside `main.js` and every picture of a place beside it (`page/build.ts`, `play/page-host.ts`). While it does, a face not yet met is withheld from the app and not from the network. That is today's state, and nothing here makes it worse; reworking the page onto the route would be work on a client the phone is about to drop. It closes once the phone no longer loads the page: PR 4 deletes the WebView (§6), and CON-38, which takes the page's app mode out of the table, also stops a table started for the phone (`--seat-lan`) serving the page's files. The browser page on this Mac (`--seat web` alone, on 127.0.0.1) keeps its files as a developer's tool.

**The `Screen` the reducer builds** (a sketch; the Swift types land with the reducer):

```
Screen { lines[], top, me, dock, where, people, map, sheet, live }

Line   { id, beat, spans, who?, to?, title?, cap?, meets?, opener?, picture? }
beat   narration | speech | words | act | fact | refused | place | opener | picture | note | info | end
spans  [{ t, person? } | { roll }]            person makes a name tappable; roll is a token "no. 11"
meets  [{ person, name, face? }]              the face at the line's start, once per chapter
opener { name, look?, picture?: { url, focus, shows } }    no picture = title page
note   { id }                                 "New ink on the map." with its button; opens the map at that note
fresh  a mark on the row the scroll stops at, so a new picture is not scrolled past

top    { title, turn? }
me     { name, face, health, conditions }
dock   { ask?, chips, budget?, moves?, card?: { choices, votes, own?, fell?, decided? } }
where  { place: SeatPlace, plan?, tokens[], labels[], walk? }
people { lists[] }                            grouped as PEOPLE_WORDS groups them today
map    SeatMap                                as designed in party-map-design.md §5
sheet  { groups[] }                           the hero's sheet as data
live   { busy?: { on, who[], lands? }, preview?, stage?: { roll, faces }, answering? }
```

**What the reducer takes.** An action: a seat message, or one of the three things the page's reducer already takes from its own side (`reduce.ts`): the answer was sent (`answered`: the ask closes and the dock waits, and the ask is kept so that a `refused` reopens it), the roll was shown on the stage (`settle`), another window took the seat (`replaced`). The store dispatches them; no view changes the `Screen`. The recordings behind the goldens hold these actions in order with the table's messages, so the waiting dock and a refused answer are in the goldens too.

View state, kept out of the reducer because it is about this screen and not about the game: which page is shown, scroll position, which roll ids the die has already played, the text typed but not sent, and which map lines have already been drawn in.

## 6. The app

```
Packages/TableKit/
  Sources/Seat/       socket, hello and its hash, resume, Codable seat messages, events and prompts
  Sources/Screen/     the reducer: (Screen, Action) -> Screen, pure; dock state, the lens, labels, the sheet
  Sources/TableUI/    SwiftUI views, theme tokens, Literata, the 16 marks, previews from golden screens
ios/FinePrint/App/    wiring: TableScreen picks the native table; Carrier, sign-in and relay as they are
```

- `Seat` and `Screen` are pure Swift with no UI import, and their tests run under SwiftPM. `Screen` imports nothing but `Seat`'s types: no socket, no clock, no random number, so a recording always builds the same screen.
- `TableUI` is a library so the Mac target (CON-39) reuses every view. Views are functions of `Screen` plus the view state of §5. No view reads the socket.
- A `TableStore` (`@Observable`, in the app's wiring) feeds the seat's messages and the app's own actions (§5) to the reducer and holds the current `Screen`.
- **Bundled:** Literata (two variable fonts and `OFL.txt`), the 16 Lucide marks as template images (ISC licence beside them), the app icon. This amends 0098's "fonts live in the page"; the hand fonts of the map stay out of the app, as 0106 says.
- **Limits:** SwiftLint's 300-line file and 40-line function limits hold; the story's paragraph view (§7.2) is the one UIKit bridge and gets its own file. The reducer is split by concern across files, as `reduce.ts`, `chrome.ts` and the rules in `app.ts` already suggest.
- **No switch-over** (Stas, 2026-12-04; §15, row 16). Stas plays the 4a exit (CON-37: Mill s1 and s3) on today's app, with the page in its WebView. PR 4 then deletes the WebView outright, with no switch between the two tables, and waits for CON-37 if it has not been played. Between PR 4 and PR 8 the native table has no Who's where, Map or People. The page stays in nat20-table, frozen, for the browser seat and as the source of the goldens (§4), which is what 0093's "revisit when" foresaw for it; whether it ever leaves is a later decision and no PR here.

## 7. The screens

All sizes are points on a 390 × 844 phone. The boards carry no status bar. On a phone with a Dynamic Island or a notch the opener's picture runs to the top edge, under the status bar and the island, and the top, the dock and the bar keep to the safe area (59 from the top and 34 from the bottom on an iPhone 14 Pro Max, 430 × 932); one board of the prototype sets Story into that phone. Colours are Fine Print tokens; glass is the system's Liquid Glass tinted by nothing except where noted.

### 7.1 The frame: bar, top, dock

- **Bottom bar** (glass capsule, 56 high): four items, mark over word: Story, Who's where, Map, People. Tap any of the four. The swipe runs over the first three, as decided (story, Who's where, map), so the map has one edge to hand over at and not two; People opens from the bar only. A swipe keeps the 2026-11-24 transition (the next page slides over, the page beneath moves at a third of the speed and darkens). The current item is ink on `fill`, the rest `ink-2`.
  - The system tab bar is used if it can follow a swipe (`TabView` with the dock as its bottom accessory, minimising while the story scrolls back); if it cannot, the bar is our own glass capsule with the same look. PR 3 finds out on the simulator before anything is built on it.
  - A dot in `accent` on Map from the start of a game until the map is first opened, so the legend is read before the first deed, and again on new ink (party-map §6.1). A dot on Story when a question opens while the player is on another page.
  - This replaces the top switch, the page dots and the one-time swipe hint of the current page. «Карта» is a button beside «Люди» and the third swipe page, as decided on 2026-11-28.
- **Top** (glass, 44 high): leave `‹` on the left; a title pill in the middle (place name; the turn line in a fight); "Settings" on the right, the mark with its word, as 0098 asks of every mark. Nothing else.
  - **No pause** (Stas, 2026-12-04). First the control went, on the prototype; then the pause itself: «Убираем паузу совсем она не нужна». The app sends no `pause` and draws no paused state, and the table drops its own pause before the goldens are written (§14), so no golden holds it. A locked or backgrounded phone still makes the table wait, because the relay waits for it (CON-36, decision 0105); that is not a pause and shows nothing new. Managing a session, if it is ever wanted, is its own task later.
- **Dock** (glass, above the bar; with no question open it is the health line and one line under it on every page; with a question or a card open it is whole on Story, and on Who's where, Map and People the health line and one line that says so, so a player reading the note that bears on a card still sees the card is waiting; a tap on that line returns to Story; Who's where joined them on 2026-12-23: in a fight the moves covered half the yard and the party on it, «UI действий закрывает карту»): the hero's health line first (below), then the moves the table offers, the card when one is drawn, and under them the field, the full width of the dock. The health sentence lives on the sheet, not beside the question: Vera read "No serious wounds to be seen." next to "What do you do?" as its answer (§16). It follows the prompt:

| Prompt | Field | Extra |
|---|---|---|
| explore | open, "Or say your own" | three suggested lines (decision 49, below); the moves the table offers wait in "What else" |
| combat turn | open | the moves as lines, each with a mark for its kind, what it costs and whom it is aimed at; under them "What else" and "End turn" |
| pick | closed | the pick list, back |
| reaction | open, "Or say your own", as the page has it | one reaction offered: yes or no; several offered: each as a numbered button, and no |
| answer | open, the Narrator's question above it | none |
| card | open, "Or say your own": typed words are the player's own move (0083) | the card: 2 or 3 choices, the player votes first (0062); the others' votes, the line that fell and the decided mark as they arrive |
| surrender, level-up, road | open for surrender, closed for the other two | the moves the table offers, as the page draws them today |
| no question open: the Narrator is telling, or the others play | none | folded to two lines: the hero's health, and under it who at the table is thinking (below). When a question opens the dock opens whole, and the last line told stays in view above it (Stas, 2026-12-04) |

**Layout: moves first** (Stas, 2026-12-04, picked from four drawn on the prototype's Dock page: today's field-first dock, the same tidied, moves first, and one quiet line with the moves behind a button).

- With a question open the dock is, top to bottom: the hero's health line; the moves the table offers, each a whole line (44 high, the sentence in full); then the field. The field reads "Or say your own", so the offered moves lead and the player's own words stay in plain sight. Send appears once the field holds words: a round arrow inside the field, at its last line (below).
- "What else" is the last line, drawn quieter, and only when the table has more moves than the lines show.
- A card's choices and a reaction's answers are the same lines, with the card's text or the reaction's lead above them. Votes arrive as faces at a line's right; the player's own vote is ringed in `accent`. A move and a card's choice are never filled with the accent: the dock does not lean on an answer there.
- A reaction is the exception (Stas, 2026-12-04: «красить рекомендуемое действие»): the reaction on offer is filled with `accent`, and "no" under it is the quiet line. With several reactions on offer nothing is filled, because the table names none of them over the others; each is an ordinary line and "no" stays quiet.
- A fight turn uses the same whole lines, with a mark (Stas, 2026-12-05, picked from three drawn on the prototype's Fight dock page: even tiles, lines with a mark, and four tiles in a row led by their marks). He had played a fight on his phone, where the tiles came out in different sizes and a move read "Longsword strike → goblin 1 (walk)". The arrow and the brackets go: a move's name, its target and its cost are three things, each in its own place.
  - A line is 48 high. At the left, the mark for the kind of move, in a 30 circle. Then the move's name, with what it costs under it in `ink-2` ("Action", "Bonus Action"). At the right, whom it is aimed at: the target's face (20) and name, and under them `footprints` with the table's word "walk" when the target is out of reach. A move that opens a pick of targets says "another target" there, with the row's arrow, and has no face.
  - The marks, by the kind of move: `sword` a strike, `flask-round` a potion, `heart-pulse` healing yourself, `shield` defending, `footprints` going somewhere, `sparkles` a spell, and `hand` for anything else, so a move the app does not know still gets a mark. The mark never replaces the name: two potions have one mark and differ by their targets.
  - Under the lines stand two quiet halves of one row: "What else" with `ellipsis` at the left and "End turn" with `hourglass` at the right. "End turn" was a bold line of the full width, the heaviest thing in the dock; it is now no louder than "What else". It keeps the right half when the table has no more moves to show, so it never moves under the thumb. From decision 57 it fills with the accent once the dock has no line left to offer (§8.1).
  - When foes are ready to give up, the table's line that accepts it comes first and takes `handshake` (AGT-169 in nat20-table); "Fight on" takes `swords`, here and in the surrender question.
  - What it needs: the move's name apart from its target, the target (who, and whether in reach) and the kind of move. The table already sends the target and the kind with a choice that has them, and the name only joined into the label. The app never cuts the table's label apart to find the name; the table sends it as a field of its own, which is an addition to the seat wire and no change to the page. The Swift screen's move gains the three, under "Swift first, page frozen" (§4).
- **Once the turn's main move is made** (Stas, 2026-12-05, decisions 32 and 33, after a first-time player's first fight on the phone; the Fight dock page's lower rows). The dock said "Dash, Disengage, Dodge, …, Longsword strike, Unarmed strike: no strength or charges are left for this", and she asked where her strength and charges had gone; under it stood a healing potion for the hero, who was unhurt, and she did not see why she would want one.
  - **One told line, no list.** When the turn's action is spent the dock opens with one line in the system font, `ink-2`: "Your main move this turn is made. You still have time for something small." (Russian: «Главное дело этого хода сделано. Осталось время на что-то небольшое.», which addresses nobody.) With no Bonus Action left it is the first sentence alone; from decision 57 it is that whenever the dock has no line to offer (§8.1). The moves that are closed are not listed in the dock; they stand in "What else" under "Not now", each with its own reason.
  - **The reason is the true one.** The engine closes a move with one reason, `insufficient_resource`, whether the turn's action is gone, the move's own uses ran out or the walk is too long, and the table had one sentence for all three; the English seat showed the engine's own sentence, "The actor lacks the resources this option costs." The table tells the three apart by the turn's `budget` and the move's `cost`, in both languages: "No time left for this on this turn." (in Russian the sentence `action_already_used` has today), "Used up; it comes back after a rest.", "Too far to walk this turn." The table has such sentences in Russian only; the English ones are new No engine sentence reaches a player.
  - **A line needs a reason.** After the main move, the dock's lines hold only a move the dock can give a reason for: a strike the hero can still make at a foe, and healing for someone hurt. Healing (a potion, Second Wind, a healing spell) stands in the dock only for a creature the table shows as bloodied or down, the hero included, and that rule holds before the main move too. The reason stands at the right, under the target's name, in `harm`: the table's band word for bloodied, and "unconscious" («без сознания») for down, because the band's Russian word «вне боя» under a potion was read as "the potion works only out of combat". What is left of a move that runs out stands under its name in place of its cost: "2 left".
  - **Nobody hurt, no strike left:** no lines. The dock is the told line, "What else" and "End turn", and the field. Every move the table offers is still in "What else"; Action Surge is there too, and coming forward after the main move is a question for later, not decided here.
  - What it needs from the table: the told line and the three reasons as its words; a choice that heals says so, so the app stops guessing it from the move's id; the health bands already ride the seat's `situation`.
- **Going somewhere: why first, then where** (Stas, 2026-12-23, decision 37; picked from three drawn on the canvas's Go menu page: a grouped list, why first, and the map as the menu). He had played the mill yard's first round on his phone. "Go" opened a list where each goblin stood twice, once to walk and once to Dash, each with its feet in the label, and "Back" was the last line of a long scroll: «Меню идти очень кривое». Players at a table say where they go by what they mean to do there: to a foe to strike it, beside a friend to shield or heal them, behind something, back out of reach, out of the place. So the pick asks that first.
  - **The back button is at the top left of every pick**, beside its title, never the last line: Go, the targets of a strike, a spell's targets, an item to give. A pick that goes two steps deep names the step it returns to ("What for").
  - **Step 1, "Go. What for?"** («Идти. Зачем?»). One line per purpose, 54 high: the mark in a 30 circle, the purpose, and under it in `ink-2` what is there or what it costs. At the right, the faces of whom it leads to (foes, friends) or the row's arrow. A purpose with nowhere to go is not shown, so the list is never longer than six:

    | Purpose | Russian | Under it | Shown when |
    |---|---|---|---|
    | At a foe | К врагу | stand next to one, to strike; with a foe beside the hero already, "walk up to another one" / «подойти к другому» | a foe stands apart from the hero |
    | Beside a friend | К своим | shield them, hand a potion | a friend stands apart from the hero |
    | Behind something | За чем-нибудь | the place's props, by name | the place has props; a place to stand, not yet shelter (below decision 37) |
    | Somewhere else | Куда-то ещё | the other named spots | the place has a spot that is no thing and no way out: the fork, the porch |
    | Step back safely | Отойти без удара в спину | but no strike this turn / но ударить в этот ход уже не выйдет | a foe stands within reach of the hero, and a place no foe reaches is a walk away |
    | To a way out | К выходу | the ways out, by name | the place has a way out |

  - **Step 2** lists the places of that purpose, one line each, 48 high: the face or the mark, the name, and at the right the reach. "on foot" («шагом») in `ok` with a check when a walk reaches; "running: no strike this turn" («бегом, без удара») in `ink-2` with `zap` when only a Dash reaches, because a Dash takes the turn's action. A foe or a friend carries under its name where it stands ("by the woodpile", «рядом поленница»), so two goblins are told apart by place and not only by number; a thing or a way out carries the foes standing at it. A place out of reach even running is not a line; one quiet line under the list names it ("Too far this turn: goblin 3.", «В этот ход не дойти: гоблин 3.»), and before it any foe already beside the hero ("Next to you already: goblin 4."). Where a purpose has nothing in reach, its nearest place is a line all the same, "part of the way" («часть пути»), so a far foe can still be walked towards. Drawn for "At a foe" on the canvas, "Which one?" («К какому?»). A purpose with one place moves there at once from step 1, with its reach under the purpose instead.
  - Each place is one line: the walk and the Dash are never two lines for one place again. Where both reach, the line walks; running is chosen only where walking falls short.
  - The words under "Step back safely" and after "running" come from the move's cost: a Disengage or a Dash that costs a Bonus Action (a Rogue's Cunning Action) says "and you can still strike", or only "running".
  - Out of a fight, "Go" keeps today's list of places, with the back button at the top.
  - **What the table sends** (nat20-table CON-111, table #902): the purpose, the reach and its words, the line under a name, the pick's title, the step Back returns to and the quiet line, each a field of its own, so the app groups and tags and never reads the label; the act "Disengage, then go" beside "Dash, then go", so "Step back safely" is one tap; and a place's kind from the place record. An older table sends none of it, and its picks stay plain lines under the new back button.
  - **Where the build differs from the boards** (2026-12-24): "Leave the yard" is "To a way out" and places read in their dictionary form («рядом поленница»), because the place records hold one Russian form of each name; landmarks go under "Somewhere else", since nobody stands behind a fork in the road; and the two lines after Vera's second reading, "walk up to another one" and "Next to you already".
  - The map as the menu (variant C on the canvas: tap a face or a place on Who's where, with a walking and a running ring) is kept for later: Who's where does not yet draw every place reliably (faces and names scale with the plan, so a small room gets huge faces and clipped names), and that is fixed first.
- **The hero's health is the dock's first line** (Stas, 2026-12-25, decisions 39 and 40; picked from five drawn on the canvas's Thinking page: a fifth item in the bottom bar, a capsule under the top, a capsule on the dock's corner, an upright bar in the story's right margin, and this one, drawn by Apple's guidelines at his asking). The hero's portrait is gone from the dock: he found it one thing too many beside the field, and while a companion thought it stood where the thinker's face should have been.
  - **What it is:** the hero's name, a heart, the bar, "17 of 20" and a row's arrow, in one line 28 high at the top of the dock, on every page, in a fight and whenever the hero is hurt (decision 51, below), and never while the player types. The name is the system font, semibold, `ink`; the number `ink-2`. The bar is SwiftUI's own `Gauge` in its linear capacity style, tinted, and nothing drawn by hand.
  - **The name, not the word "Health"** (Stas: «А почему там Health а не Bren?»). The heart says what is measured. The name says whose it is and whose sheet opens, and with the portrait gone it is the one place on the screen that always says whom you play.
  - **It opens «Лист».** The portrait was the sheet's only door, so the whole line takes it over. The line is 28 high, the least Apple allows for a control on the iPhone; its touch area is 44, with the dock's padding above it and the gap under it, never the row below.
  - **One colour at a time, and it turns at half** (decision 40). The heart and the whole filled part are `heal` above half of the hero's Hit Points and `harm` at half or fewer. Half is the rule's own line: the table calls the hero "bloodied" («в ранах») from there, and from there the dock offers healing (decision 33), so the bar, the word and the offer turn together. The build of 2026-12-05 turned at a quarter. At 0 the bar is empty and the heart stays `harm`. The colour is never alone: the number stands beside it.
  - **Not segments, not three colours at once.** Both are drawn in Apple's macOS section on gauges, and Stas asked about both. With segments one segment is one unit ("The number of segments matches the total capacity"), which is 20 slivers for this hero and more at every level. Bands of three colours in one bar show red to a hero who is whole.
  - **VoiceOver:** one button, "Bren, health: 17 of 20", with the hint that it opens the sheet.
  - **While the player types** the line folds away with the moves, so the keyboard leaves the story the room it has today. It stays with a card or a reaction, as their lines do. This state is not drawn on the canvas.
  - **Only when it says something** (Stas, 2026-12-26, decision 51: «строка здоровья нужна только в бою или когда она не полная»). The line stands through every fight, and out of one while the hero has fewer Hit Points than their most. A hero who is whole and not in a fight has no line, and wherever this section says "under the health line" the rest of the dock moves up. After a healing that fills the bar, or a fight that ends with the hero whole, the line stays until the next question opens, so the player sees what the healing did.
  - **What it costs:** 34 points of the story, a little over one line, while it stands.
  - **From Apple's guidelines** (read 2026-12-25): "Write succinct labels that describe the current value and both endpoints of the range." (Gauges); "When status feedback is available near the items it describes, people get important information without having to take action or leave their current context." (Feedback); "Avoid relying solely on color" (Color); "Use a tab bar to support navigation, not to provide actions." (Tab bars), which is why health is not a fifth item in the bar. The dock stands where the system puts a tab bar's bottom accessory; the bar itself stays ours, as built, because the pages under it are swiped.
- **Who the table waits on** (Stas, 2026-12-25, decision 38; picked from three drawn on the canvas's Thinking page: the thinker's face in the dock, the line opening in the story, the whole party in the dock; he took the second, and then the third with it, once it was plain that several think at once). On his phone the dock had shown his own face beside the grey words «Торва думает», and nothing moved while a companion took four to sixteen seconds. The story shows whose line is coming (§7.2). The dock shows the table:
  - **The row,** with no question open, under the health line: the Narrator's quill (`feather` in a `fill-2` disc) and then every companion's face, 28 each, in the party's order, never changing places; then "Not your turn yet" («Пока не твой ход») in `ink-3`. An empty line read to Vera as something that had not loaded, and "Listening" («Ты слушаешь») as a question to a child who has drifted off.
  - **A ring breathes around everyone who is thinking now**, 1.5 thick in `ink-2`, 4 outside the face, 2.4 s a breath; the rest stand at 45%. More than one ring at a time is ordinary: while one companion answers, the others decide whether to speak up, and at a scene's end all of them write down what they will remember. A ring that stops with no line in the story means that companion kept quiet.
  - **On the player's turn** the row gives way to the moves and the field.
  - **When the waiting row is out of sight** (the story scrolled back, or another page open) the words name the wait instead, as today ("Torva is thinking", "The Narrator is thinking"), and a tap on them returns to the foot of the story.
  - **Reduce Motion:** the ring stands still around those who think. **VoiceOver:** the row is one element, "Not your turn yet. Thinking: Torva, Maren", and is not read again as rings come and go.
  - **A foe never has a ring** (Rule 3). A foe's turn is played by the Narrator and shows as his.
- **The reader's line** (Stas, 2026-12-25, decision 41; the canvas's page "The reader's pace"). While text he has not read waits under the dock, the line under the hero's health is one quiet button of the full width, 48 high, in place of the table's row, "Turn the page", the fight's button and even an open question: **"Read on"** («Читать дальше») with `chevron-down`. A tap shows the next page of the story (§7.2).
  - **His turn never covers what he has not read.** A question opens the dock whole by itself when everything unread fits above the whole dock. Otherwise the line stays: "Read on" while some of it is unseen, and then **"Your turn"** («Твой ход») with `chevron-up`, in `accent`, when all of it is on the screen but the moves would cover some. A tap opens the dock, and it stays open for that question. A keyboard that is up counts as having read. A card he has already answered folds the same way: its one line is the choice the table decided on, or his own while it has not, and a tap opens the votes.
  - **No number.** "3 more" was drawn first. Beside the companions' faces Vera read it as three more people who had not moved yet, and beside a question as more things to do (§16).
- On a 390 width it stands 258 high with three moves and 322 on a fight turn with three moves (224 and 288 before the health line), and 102 with no question open, against 126 for the dock of 2026-12-04, whose one line of chips runs off the screen at three moves. The fold with no question open is what pays for it.
- The states other than the open question (the player's own words, a fight turn, a card after the vote, a reaction, no question open) are drawn for this layout on the same page, in English, in Russian and in the dark theme, with the keyboard up beside them. Stas took them as drawn, with the reaction's fill as his one change. Two of those boards are replaced since: the fight turn and the keyboard, by the Fight dock page (2026-12-05, above and below).
- With the keyboard up the bar gives way and the dock rides on the keyboard. While the player types, the table's moves fold away (Stas, 2026-12-05): the dock is the field alone, 48 high for one line of words, and the story gets the room back; on his phone a fight turn with the keyboard up had left three lines of it. The moves return when the keyboard goes. A card's choices and a reaction's answers do not fold: they are the question being answered. This replaces the keyboard board of the Dock page, where the lines stayed in reach.
- **The send arrow stands inside the field** (Stas, 2026-12-26, decision 48). The word "Send" stood beside the field and took over a quarter of its row, so «Ладно пошли найдём девочку» wrapped at 240 points of text and the dock stood 88 high; the grey field inside the glass added a second layer of padding.
  - While the player types and the moves are folded, the glass is the field: no grey ground, corners of 24, 48 high for one line and 22 more for each line after it, up to four; then the words scroll.
  - With moves, a card or a reaction above it the field keeps its grey ground (`fill`, 44 high, corners of 22), with the arrow in the same corner.
  - The arrow is a circle of 36 in `accent`, at the trailing bottom corner, so it keeps to the last line as the field grows. Its touch area is the whole corner, 48 by 48 (44 by 44 in the grey field). It shows only when there are words. VoiceOver reads it as "Send" («Отправить»).
- **The hero's portrait stands beside the empty field** (Stas, 2026-12-26, decision 50): a circle of 40 at its right, 10 from it, level with its last line, its touch area 44. The first letter sends it off and brings the arrow; an emptied field brings it back. A tap opens «Лист», and the question is still open when the sheet closes. With the moves folded and nothing typed yet it is its own circle of glass, 48, beside the glass that is the field.
  - He first had it in the arrow's own corner. Drawn moving, side by side, he took the portrait beside: two things that mean different things do not melt into each other in one spot. It costs the empty field 50 points of width, and a field with words nothing.
  - Decision 39 took the portrait out of the dock because it stood beside the field at all times. Now it is there only while nothing is written.
  - It stands by every open field: in a fight, on a card and on a reaction too. With no question open there is no field and no portrait, because a face in that row means "thinking" (decision 38).
  - So a hero who is whole, out of a fight and waiting for the others has no door to the sheet until the next question opens. While the hero is hurt or in a fight the health line is that door.
  - With no portrait file it shows the initial, as every face in the app does, because it is still the way to the sheet. VoiceOver reads the hero's name, with the health line's hint that it opens the sheet.
- **How the portrait gives way to the arrow** (Stas, 2026-12-26, decision 52; from his recording of Telegram's field on the iPhone, read frame by frame, and tried on a [moving prototype](https://claude.ai/artifact/TvREbarXrB1ovF9QAkfrDg)).
  - **The words never wait.** The letter, or a whole suggested line, stands in the field at once and the placeholder goes at once. Only what is at the right moves.
  - **The field's right edge travels** into the portrait's place and pushes the portrait off past the dock's edge. The portrait keeps its size and never fades: it leaves, and comes back from where it went.
  - **The arrow grows out of a blurred dot** in the field's corner and rides with that edge: scale from about 0.1, blur from 5 and opacity from 0 to 1, sharp by about 0.17 s. Emptied, the field plays it all backwards at the same speed.
  - **One spring for all of it:** response 0.33, damping 0.9, which fits the recording to 1.5% (half the way in 0.1 s, nine tenths in 0.18 s, no bounce to be seen). It starts when the field turns from empty to not empty or back, never on each letter, and it can turn round halfway. The arrow takes a tap from its first frame, and the portrait takes none once it is leaving.
  - **Not copied:** Telegram's plane flies into its button from the corner, and its sticker mark turns into a face. Those are its own.
  - **Reduce Motion:** the field changes its width at once; the arrow and the portrait fade.
- **Three suggested lines out of a fight** (Stas, 2026-12-26, decision 49). They return from the terminal table, where AGT-49 had them and the Rust table did not take them over. Drawn on the same day beside two others: on request behind a word in the field, and over the keyboard while the field is empty.
  - **What they are:** three different moves for this hero at this moment: something to do, something to say to someone present, and another way at it. Each is a whole line like the table's moves, and never longer than 60 characters. They are written by a model call that reads only what an AI player in this hero's seat would read (Rule 3) and has no tools (Rule 4).
  - **A tap never sends.** It puts the line into the field, the arrow takes the portrait's place, and the keyboard stays down. The arrow sends it. A tap on the field opens the keyboard to change the words. A tap on another line replaces a suggestion that was not changed.
  - **The player's own words are never overwritten.** Once the field holds a word of theirs the three lines are gone, keyboard up or down, and they return when the field is empty.
  - **They never hold up the question.** The field is open at once and the lines come when they are ready. A call that fails, or whose lines are not there 15 seconds after the question, says nothing, and an answer that comes after the player has sent their words is dropped.
  - **The wait is hidden first, and shown only when it is left over** (Stas, 2026-12-26, decision 53). The table asks for the lines as soon as the last text before the question is whole, while the phone is still writing it out at the reader's speed. Lines that are ready when the dock opens are simply there: no bars, no fade.
    - **Late: three bars hold their places.** The dock opens at once with three rows of 44 on the lines' own ground, each with a grey bar where the words will stand (74%, 86% and 62% of the width). They take no tap, and VoiceOver passes over them.
    - **A glare crosses each bar three times,** 1.5 s a time, each row 0.11 s after the one above, and then stands still. It never runs past 5 seconds beside text that is being read; the bars wait on without it.
    - **The words come up in the same rows,** from the top, 0.07 s apart, over 0.24 s, while the bars fade. A line that needs two rows of text grows by 20 with the spring above. The dock is fixed at its foot, so the field never moves.
    - **None by 15 seconds, or a failed call** (Stas, 2026-12-26: 15, not 5; in his first game 6 of 25 questions lost their lines at 5, and he answered none of those six before 29): the rows close with the same spring and nothing is said.
    - **The player taps the field first:** the bars fold as the lines do. Lines that come meanwhile wait behind the keyboard.
    - **Reduce Motion:** the bars stand still, the words fade in with no travel, and the rows close at once.
  - **They never cover unread text.** Lines or bars that would are held until the reader has it behind them (decision 41's measure, taken with three rows in).
  - **Only at an open question out of a fight.** On a fight turn, a card, a reaction, a pick and an answer to the Narrator the dock is as it was. The few moves the table offers out of a fight (a healing spell, a potion) wait in "What else", so no line changes places under a finger when the suggestions come.
  - **What it costs:** the dock stands 250 high for a hero who is whole, where the field alone is 68, and one more model call on the player's own plan at each such question. nat20-table's agent harness design (§3.3) has side agents off by default for that reason; suggestions become the exception there, on at a table with a human, in the PR that builds them. If the three lines make a scene read as a menu, the fallback is the drawing with a word in the field.

### 7.2 Story

A `ScrollView` of rows anchored to the bottom, 24 side margins, one view per `beat`:

| Beat | Drawn as |
|---|---|
| narration | Literata 18/28, `ink`; rows already read drop to `ink-2` |
| speech | a 28 face, the same size in every line (below), and the name as a label in the system font, the words in Literata |
| words (the player's) | as speech, the name in `accent`, at the trailing edge with the face outermost, the words on a `fill` ground (below) |
| act | one line in the system font, `ink-2` |
| fact | the engine's fine print, 12.5/17 serif; its rolls fold into one quiet line under it (below) |
| refused | the table's line when a move is refused or already spent, in the system font, `ink-2`; never "you typed it wrong" |
| note | "New ink on the map." with «Показать», after the narration that told the deed |
| place | an eyebrow in small caps over the next row |
| chapter page | a new place takes the whole story page for a beat before its scene: the place's drawing, its name, a hairline, its `look` (below) |
| opener | full bleed: the place's picture cropped around `focus`, height min(4:3 of the width, 70% of the screen), a scrim, the name 27/30 in white at the bottom left; parallax 0.85 capped at 8%, off under Reduce Motion |
| opener without a picture | the title page: the name, and `look` in italics |
| picture (a road card's) | in the line, radius 14, opens no chapter (0107) |
| info | a ruled block in the system font |
| end | a centred closing line and "leave the table" |

- **Whose words: the player's own at the right** (Stas, 2026-12-25, decision 44). As in a messenger, what he said stands at the trailing edge, and the Narrator, the companions and everyone met stay at the leading one.
  - **The block moves, not its lines.** The name stands by the face and the text ends beside it; inside the block every line starts at its left, since Apple's guide aligns a paragraph by its language and not by its place ([Right to left](https://developer.apple.com/design/human-interface-guidelines/right-to-left)). A short line is as wide as its words; a long one reaches no further left than where the companions' words begin.
  - **A quiet ground under his words only** (Stas, 2026-12-26, decision 45): `fill`, the input field's own grey, radius 20 and 6 at the corner by the face, padding 8 and 12. Without it a block set at the right has a ragged left edge and hangs loose. The companions have none: with a ground under everyone the page turns into a chat, their words weigh more than the Narrator's, and the talk with the reeve loses two lines of text a screen.
  - **The side is never the only sign.** The name in `accent` and the face stay: a chat study for a W3C symposium had a participant with partial sight who never noticed the messages on the right ([paper 107](https://www.w3.org/WAI/pages/about/projects/wai-coop/paper107.html)). VoiceOver reads the name before the words, as for everyone.
  - **Only what he said.** His deeds (act, fact) and the rolls are the story's lines and stay at the left. So a fight, where he hardly speaks, looks as before.
  - **On a wide window** the right is the edge of the reading column, not of the window, or his words stand too far from what they answer.
- **The page waits for the reader** (Stas, 2026-12-25, decision 41). In the mill's yard seven told lines came in 36 s, about 300 words a minute, and the story ran to its foot at each of them: «игрок не успевает но экран продолжает скролится». Over 35 fight rounds of four games 9 outran a reader of 240 words a minute. The lines keep coming at the model's pace; the page now moves at the reader's.
  - **The first unread line** is the first one told after the player's last answer; once he has turned on, it is the first line that was not wholly on the screen when he did.
  - **The story follows new lines to its foot only until that line reaches the top**, 8 under the bar. Then the page is full: it stands still, new lines land under the dock, and the dock says "Read on" (§7.1).
  - **"Read on"** brings the first line not wholly seen to the top, in 0.45 s, and the story follows from there again. A line taller than the page moves up by a page less two lines of text. Scrolling on by hand does the same as the tap.
  - **Scrolled back**, nothing moves the page but the reader (app #100): "Read on" brings him to the first line he has not read.
  - **The waiting row and the Narrator's words as they come** are lines like any other: they never push the first unread line away.
  - **Reduce Motion:** the page changes without the slide. **VoiceOver:** the button is "Read on"; what it brings is not read by itself.
- **The story is written out word by word** (Stas, 2026-12-26, decision 46; [the moving prototype](https://claude.ai/artifact/9jj2xJ1XrAiw4YrP5V1ejd)). With the page standing still, lines still landed whole, and the page jumped at each one: «сделать плавный скролл может быть даже дать небольшой изинг. И сделать задержку на вывод каждого слова». Now the text comes at a reader's speed, whatever the model's.
  - **One paragraph at a time.** The page makes room for the whole paragraph and glides to it once; when it stands, the words come up one after another, each in 0.28 s; the next paragraph waits for the last word. The words take their places from the start, so no line moves while it is written. A paragraph that does not fit under the first unread line waits for "Read on", as any other.
  - **The speed** is the player's, a slider in Settings (§7.6): 120, 240, 360 (the default), 480 words a minute, and "at once" («сразу»), where the words show as the table sends them. A full stop takes about one word's time more, a comma a third of one; the average over a game is the number on the slider.
  - **What is written:** the Narrator's words, what companions and everyone met say, and the lines of their deeds. The player's own words, the engine's fine print and the fight's block land whole; the rolls of a line show after its last word.
  - **A tap on the story** finishes the paragraph.
  - **After the last word, and not before:** the moves, "Turn the page", "Into the fight", the way out at the end, the dot on Story, the vibration and, from decision 56, a change of the hero's Hit Points on the health line (§8.1). Until then the dock shows the party as it does while the table waits (§7.1).
  - **Whole at once:** what was told before the phone caught up with the table, what lands while the player is on another page, and everything under Reduce Motion or VoiceOver.
  - **What it needs from the table:** nothing new. The table sends the Narrator's line while he writes it, by whole sentences, each past the narration guard (nat20-table CON-125, `preview`), and the pen starts on the first one. A line taken back is taken off the page.
- **A stop before every fight** (Stas, 2026-12-25, decision 42). The yard's opening and its first blows were seven seconds apart. Now the story stops when a fight begins, and the fight begins on the reader's tap.
  - **The block** stands in the story after the last told line, between two hairlines, and stays there afterwards: "Against you" («Против тебя») in Literata 22/28, semibold; a row for each place the foes stand at, with their faces (36, one over the other), their names joined ("Goblin 1, 2") and the place under them in `ink-2`; and one line, who begins: "Goblin 2 goes first." («Начинает гоблин 2.»), or "You go first." («Начинаешь ты.»). Whoever came with the fight, such as a card's wolves, is named a moment later, when the table first shows them: until then nobody knows whose side they are on.
  - **The place** is the nearest landmark within 15 feet, in the words the Go menu uses ("by the woodpile", «рядом поленница»); "beside you" («вплотную к тебе») for a foe within reach; "in the open" («на открытом месте») for the rest. A foe whose place the table has not told yet (wolves a road card has just called up) stands with the name alone. No feet, and nothing of the foes' health (Rule 3).
  - **The dock** is the health line and one button filled with `accent`, `swords` and "Into the fight" («В бой»), as "Turn the page" is drawn, on every page. Who's where shows the yard as it stands before the first blow, so the reader can look at it first; the tap brings them back to the story.
  - **Nothing of the fight shows before the tap:** no line, no Hit Points, no turn in the title pill, no step on Who's where, no question (spec R2). The table is not asked to wait: it plays on and the phone carries its model calls, so the first lines are mostly there when he taps.
  - **Every fight**, the second one in the same place too. A fight the app joins in the middle, or rebuilds after a restart, is not stopped again; its block stands in the story. A phone that lost its connection for a moment still stops.
  - **What it needs from the table:** nothing new. `combat_started` names the fighters in their order, and the `situation` before it says where they stand.
- **The reader turns the page** (decision 34; the Fight dock page's lower rows, board "Turn the page"). On the road to the mill a first-time player had not finished the Narrator's last lines when the chapter page took the screen, and the fight began at once: the page opened the moment the table named the new place and held a second and a half at most. Now the old place keeps the screen. The dock becomes one line with `book-open`, "Turn the page" («Перевернуть страницу»), and everything the table sends from the new place's line on (its lines, its pictures, a question) is held until the tap; the place's pictures are fetched meanwhile, so the chapter page that follows the tap mostly holds its least. The first place of a game opens by itself, as does a place that opens with nothing told since the last one. On Map and People the dock's one line says the page waits, and Story gets its dot (§7.1). The table is not asked to wait: it waits for the player's answer as it always does, and the phone goes on carrying the model calls while the page is unturned.
- **A new place turns the page** (decisions 22 to 29; the canvas's Scene opening page, boards J, Q, R and S). The page holds, centred: the place's drawing, up to 132 high; its name in Literata 36, semibold; a hairline; its `look` in italics, `ink-2`. The hairline is the loader: the accent draws along it as the place's pictures arrive. The page holds for at least 0.5 s and at most 1.5 s, then the whole scene appears at once, the opener's picture first. Under Reduce Motion nothing draws and the page is swapped plainly. The page adds no words: no caption, no "chapter", no number.
  - **Fetch ahead.** When the table names a place, the app fetches its picture, its plans and the faces of those present before their rows are on the screen; a picture the table refused is asked for again when the screen's data changes. Nothing is fetched that the table has not handed out (§10).
  - **The drawing** is the one this place has on the party's map: the Dead Man's pencil, with the company's ink where the company has drawn onto it. A place with no drawing on the map takes one drawn for this page in the Dead Man's hand, made the way the map's are (nat20-table `tools/mapgen`). A drawing made for the page does not go onto the map and takes none of a place's three entries there.
  - **A drawing can have two states, and the second is earned.** The mill's places open with the Dead Man's sleeping dog until the party has met the goblins and their wolves; from then on every mill place opens with the company's wolf inked over the dog. Saltmouth opens with the gull that eyes the reader the first time, and with the gull mid-squawk at every later opening (decision 28).
  - **By place:** the mill road, yard, storeroom and cellar share the mill's drawing; the Highsteads take the hands over the ring; Wendford green takes the well, and keeps it after the company has left a man in the stocks (the hat stays on the map); Saltmouth takes the gull; a stretch of road takes the drawing of the next town on the way, or else of the nearest marked place that has one.
  - **Its colour is the page's, not the map's.** On the map the pencil is a warm grey on cream paper. Here the pencil is `ink-2`, at 1.7 times its weight on the map, and the company's ink is `ink`, so the two hands still differ and the drawing sits with the type. The accent stays the loader's alone. The repainted pieces are baked with the map's own, for the light and the dark theme; the phone tints nothing.
  - **What it needs from the table:** the drawing arrives as art the table names with the place, as the picture does. Which drawing and which state hold is the table's fact (the wolves met, the next town on the road), so the app never works it out, and a state is never on the phone before the game has reached it.
  - **No drawing, or it fails to load:** the name, the hairline and the `look` alone (§11).
- **One size of face, one edge** (Stas, 2026-12-26, decision 47). Every face beside a line is 28, a person's first line included, so all the names and lines at the left start at one edge. Until then the first line a person spoke had a face of 44, to mark the meeting; it moved the name and the words 16 to the right, and in a talk between companions the lines stood as a staircase.
- **Drop cap** (3 lines, in `accent`, Literata) is a paragraph view built on TextKit exclusion paths: `UIViewRepresentable` on the phone, `NSViewRepresentable` on the Mac. SwiftUI's `Text` cannot wrap text around a shape.
- **Names** are tappable (link attributes) and open the person's card (§7.5).
- **What was rolled** (decision 35; replaces the roll tokens). A told line that had rolls gets one quiet line under it: the die mark and "what was rolled" («что выпало»), in the system font, `ink-3`. It opens the fine print for all of that line's rolls at once: each as "Roll no. 11", what was rolled, by whom. The story no longer shows "Roll no. 56  Roll no. 57" in the accent under every blow. Rule 4 is kept where it binds: the record cites every roll by its id, the audit reads the record, and the player can still open every roll that touched the line.
- **The die** appears on the stage for the player's own roll, once per roll id, showing the engine's number. It is the wireframe d20, drawn in a SwiftUI `Canvas`; no chrome die is planned (decision 5). The build shows the bare number on a glass tile until decisions 55 and 61 land; how the die falls, and the glass it stands on, are in §8.1.
- **The waiting row** (decision 38; the Thinking page's "B + C" boards). While the table waits on a model, the story's last row is held open for the words that will come, so nothing jumps when they land:
  - **A companion thinking:** their 28 face and name, as their line will stand, with "is thinking" («думает») beside the name in italic `ink-3`, and under it three dots of 7 in `ink-2` that light in turn, 1.5 s a round. Their line replaces the dots in place and fades in. The words do not change on a long wait: "still thinking" and "thinking it over" both read to Vera as a phone that had stuck, so after 8 s the dots only slow to 2.6 s a round.
  - **The Narrator thinking, before the first word:** his own row, made like a companion's: the quill mark (`feather`, 16, `ink-2`) in a 28-point `fill-2` disc where a face would be, "The Narrator" («Рассказчик»), italic `ink-3` "is thinking" («думает») and the three dots under it. Stas asked for it on 2026-12-25: the Narrator thinks as long as anyone at the table, and his wait must show as plainly as theirs.
  - **Then his words,** as they come, in `ink` from the first one (decision 46). Until 2026-12-26 they came in `ink-3` with the quill riding at their end; Stas took the quill off («без иконки пера»), and words written out one by one need no second sign that he is still at it.
  - **Several at once:** one waiting row at a time, and only for the one whose line will land here: the companion who has the floor, or the Narrator. Everyone else who is thinking shows in the dock's row alone (§7.1), so the story never promises a line that will not come. A row whose wait ends with no line all the same is taken away.
  - **Reduce Motion:** the dots stand still; the words stay.
  - **VoiceOver:** the row is read once as it opens ("Torva is thinking"), and not again while the dots run.
  - **What it needs from the table:** who is thinking, all of them, and which one's line will land. Today `busy` carries one line of text, the newest of the waits the table holds ("Torva is thinking"), so the app can neither put a face over the dots nor show two at once. `busy` gains two optional fields: `who`, the set of those thinking, each a companion's handle or the Narrator's own value, and `lands`, the one of them whose line the story should open. It is sent again whenever the set changes. This is a contract change under nat20-table's Rule 1; an older table's `busy` keeps its one line in the dock, with no rings and no waiting row.

### 7.3 Who's where

Where the table sends a place as a model (nat20-table decision 0184), this page is that model, seen from the side and from straight above, as `who-is-where-design.md` §3 describes it: it says how the view, the names, the ring's words and the light work there. What follows is the page of a place with no model yet, and of one whose model did not open. Tokens, marks and noticers are the same in both.

- If the place has a painted plan for this time and theme, the plan fills the page, scaled to cover and centred on the party, and tokens sit on it. The plans are landscape (1600 × 893); fitted to a phone's width they would be a strip 218 high. Otherwise the table's layout is drawn: anchors as marks with their names, as the page does today. **Gap:** plan records have no feet-to-pixel frame yet; `frame_ft` on a plan record is new table data, and it reaches the app as `plan_frame_ft` on `SeatPlace` (§5; PR 6).
- **Tokens:** portraits of 40, and never more than 48 however small the room or close the pinch, with a 2.5 ring: the player `accent` with the word "you", the party `ink`, hostile `harm`, others `line`. Labels are placed by the reducer, with the page's rule ported, not by a view.
- **What is heard or seen there** (decision 68; nat20-table's `docs/design/illusion-on-the-map-design.md` §4). A spell's sound or image stands at its place as a dashed round mark in the map's ink with an icon, sound waves or a picture, and its name as everyone at the table knows it: "a hare's squeal", never that it is a trick or whose. Whoever noticed it has a filled arrow on the token's rim, in the ring's colour, pointing at the mark; the token's name moves to the side the arrow leaves free. Whoever ran to it has a thin dashed line back to where they started, gone when they move again or the mark goes. Nothing is told by motion alone. VoiceOver reads the mark as "Sound: a hare's squeal, 22 ft north-west" and a token as "Wolf 3, 46 ft north-east, turned toward: a hare's squeal" or, for one who ran there, "went to: a hare's squeal". The place comes first because Vera took the feet after "close to it" as feet from the sound.
- On the player's turn the reach is a ring with the existing line "You can get here this turn". It is a picture of the reach, as on the page; moving stays a move chosen in the dock, by purpose and then by place (§7.1, decision 37). Tapping the plan to move needs an intent that carries a point, which seat wire v1 does not have, and is not in this design.
- The plan runs under the bars, and scrolls clear of them at either end: nobody at the yard's edge stays under the dock (Stas's phone run, 2026-12-23).
- A drag pans the plan and a pinch zooms it. At the plan's edge a further drag hands over to the pager, the same rule as the map (§7.4).
- On the road, with no place: what the `where` part carries (the leg and the watch), and a link to Map.

### 7.4 Map

Exactly MAP-40's PR 4, riding as the `map` part: a zooming scroll view (`UIScrollView` / `NSScrollView`), the sheet's base by theme, pieces by id, the two-sheet switch, the legend in both hands at the foot (open the first time the map is opened in a game, folded into a "Legend" button after that: Stas, 2026-12-04, which amends party-map-design.md §6.1), the new-ink dot and «Показать», the draw-in of a fresh piece once, the dark sheet. At the sheet's left edge a further drag hands over to the pager, back to Who's where; the map is the last page of the swipe.

### 7.5 People

- A grid of portrait tiles (3 across, radius 14), grouped under the words the table already has: "With you", "You have met", "No longer alive", "Only heard of".
- **A face only once met.** A person the company has only heard of gets an initial in a dashed ring, never a portrait: the picture is knowledge, and Rule 3 holds for faces as it does for numbers. The table decides: its people data carries no portrait for a person only heard of, and the art route refuses the file (§5). This is a change: today a heard-of person gets the same portrait medal as anyone, and the registries design §6.2 keeps the dashed ring for nothing else. Vera read the ring as "someone people only talk about".
- **Person card** (sheet, medium and large detents): the portrait large, the name in Literata, `look`, the state line (here, elsewhere, last seen), and "Remembers" with what the table recorded. The picture's `shows` line is the VoiceOver label.
- **«Лист»** is the same sheet for the hero, opened from the dock by the hero's portrait or the health line (§7.1), drawn from the `sheet` part as grouped rows.

### 7.6 Before the table: sign-in, the link, settings, the developer screen

Asked for by Stas on 2026-12-04, and decided by him the same day on four points: the link only after the sign-in; Settings in three groups and no more; a way to the developer screen from the table while developer mode is on; the ChatGPT mark on the button, from OpenAI's own brand material. Today `ConnectScreen.swift` is one system form that holds the link and the account together, and the app has no settings. Four screens replace it, in the picture book's own means: paper, Literata for the name and the one told line, the system font for everything the app says, one accent button.

**The title page** (decision 31; the canvas's Scene opening page, boards T2 and "Sign in"). Sign in and Table link are one page, the book's title page, laid out as the chapter page of §7.2 is, so that sitting down at a table turns it to the first place's chapter page and the name changes where the eye already is. Centred, where the chapter page's block stands: a drawing, about 112 high; the name, "Fine Print", in Literata 40, semibold; a hairline; one told line in italics, `ink-2`. The button stays at the foot, under the thumb.

- **The drawing** is the company's quill with its drop of ink, the drawing the party's map gets at the bridge (`d_bridge_quill` in nat20-table's `tools/mapgen/input/drawings/`), in the page's `ink`, as the chapter page paints company ink. The company is The Undersigned and the game is Fine Print; the quill is theirs. It is no place's drawing and changes with nothing the party does, so the app carries it, baked for light and for dark, and the table is not asked for it. No new art was made for it. It replaces the app icon these two screens were first drawn with.
- **The hairline** is the chapter page's loader. It rests as a plain line. The accent draws along it while the phone reaches the table after a scan or "Last table"; no spinner stands on these pages but the sign-in button's own. Under Reduce Motion nothing draws. While the app starts and does not yet know whether the phone is signed in, the page stands with the drawing, the name and the hairline alone, where bare paper stands today.
- The page adds no words: every line and label is one the screens already had.

**Sign in** (shown while the phone is signed out).

- The title page, with one line in italics that says who plays the others and on whose plan, and at the foot the button "Sign in with ChatGPT" (56 high) with the ChatGPT mark before the words. The button is black with a white mark on light and white with a black mark on dark; the accent stays for what needs the player at the table. While it works the button holds a spinner and "Signing in…"; after a failure "The sign-in did not work. Try again." stands over it in `harm`.
- **Change from today (decided):** the link screen comes only after the sign-in. Today a player can sit signed out and meets "Sign in with ChatGPT so the table can go on." at a table that cannot move. A sign-in that runs out mid-game still shows that notice at the table. A link opened from another app while signed out keeps its question ("Sit at this table?") and waits behind the sign-in.
- **The mark and its rules** (read 2026-12-04):
  - OpenAI publishes the button's mark as two files, white and black: `developers.openai.com/assets/siwc/sign-in-buttons/chatgpt-logo-white.svg` and `…/chatgpt-logo-black.svg` (21 by 21, one path). The app bundles both and draws them as provided: no tint, no redraw, not as a template image.
  - Its sign-in pages (`developers.openai.com/siwc/website` and `…/siwc/ui-ux-guidelines`) give the label as "Continue with ChatGPT" or "Sign in with ChatGPT", ask for "approved OpenAI branding and assets, with a clear, accessible label", show the button in black and in white, and ask the app to say that requests run on the player's ChatGPT plan, apart from any charge of its own. The italic line says both. They give no size, radius or colour beyond that, and do not say whether the label may be translated; the Russian label stays as it is in `Words.swift`.
  - Its brand page (`openai.com/brand`) allows the logo "only when it directly relates to OpenAI services", exactly as provided, never recoloured, never more prominent than the app's own name, and not "without permission or outside OpenAI's terms"; requests go to partnercomms@openai.com. The name in Literata 40 over a 21-point mark keeps the proportion.
  - **Open, and Stas's to settle with OpenAI:** those sign-in pages describe a limited trial for selected partners, and this app signs in through the loopback flow of the spike, outside that trial. So the mark is drawn in the design and in the prototype, and ships once OpenAI has said yes; until then the same button ships with its words alone. This does not block the app (Stas, 2026-12-04).

**Table link** (signed in, no table).

- The title page, with the line "Start the game on your Mac and scan the round code it shows.", and at the foot one accent button, "Scan the code". The game on the Mac shows its table link as a QR code, and the code holds the app's own link (`fineprint://…`, the format `TableLink` reads today). Decided by Stas on the prototype, 2026-12-04: «игра на Mac показывает QR-код. Да!», then «Давай сделаем читалку QR кода с диплинк в приложение». The field, "Paste" and "Sit at the table" leave this screen: no player meets a field for a link.
- "Scan the code" opens the camera inside the app (VisionKit's scanner), full screen: four corners of a frame, "Point the camera at your Mac's screen." under them, "Cancel" at the foot. A table's code sits the player at once. Any other code is passed over without a word and the camera stays open: the player is never told they scanned the wrong thing. The phone's own Camera reads the same code and opens the app through the link, with the existing question "Sit at this table?".
- The camera refused: the same screen, with "Fine Print needs the camera to read the code on your Mac." and "Allow the camera", which opens the phone's Settings page for the app.
- "Last table: stas-air" is a line of accent text under the button, only when there is a last table, and sits the player with no scan. The Mac's name is shown without `.local`: Vera asked why a table had her computer's name with something on the end.
- "Settings", the mark with its word, sits at the top right.
- What each state does, and how it is accepted, is the product spec's (`docs/picture-book-spec.md` §5.3, nat20-app #14).
- **This screen is still a stage** (Stas, 2026-12-04): a deployed table server is to give the player a table with nothing to carry or scan. Then this page shows the tables the player can sit at, and that page is designed with the deployment.

**Settings** (a sheet; from the link screen, and at the table from the top right). Four groups, five with decision 60, six with decision 63: the storyteller's voice joined on 2026-12-17 (Stas: «в настройки переключение голоса рассказчика из пяти возможных»).

| Group | Rows |
|---|---|
| ChatGPT | "Signed in" with "Playing on your ChatGPT plan." under it; "How much of your plan is left", which opens chatgpt.com/settings/usage; "Sign out" |
| Storyteller | "Manner" (not "Voice": Vera took that for sound): "Plain", "Fireside", "Appetite", "Defence", "Dare", with a line under it on who is telling the story and that it may change at any time. Sent to the table before each `resume` and on a change; the Narrator takes it up at its next call |
| Reading | "Appearance": "As on the phone", "Light", "Dark"; "Vibrate when it is your turn" (the one haptic of §8; it moves to "In the game" with decision 60); "Text speed", a slider with five stops, its value beside it, and under it a line of the story's type written at the chosen speed (§7.2, decision 46); it hides under Reduce Motion and VoiceOver, where the story lands whole |
| In the game (decisions 60 and 62) | "Animation speed", a slider with four stops, its value beside it, and a die under it that turns as set; "Vibrate at big moments"; "Light up "End turn" in a fight" (§8.1) |
| Sound (decisions 63 to 67) | "Effects", a slider; "Your turn", "It worked" and "You feel better", three sounds each; "Music", a slider; "The Narrator's pen", a switch (§8.2) |
| About | "Version"; "Credits and licences": the SRD 5.2.1 attribution from nat20-table's `NOTICE.md`, Literata's OFL, the marks' ISC. Rule 7 asks for the attribution, and the app shows none today |

Text size, Reduce Motion and the language follow the phone and get no row. Of the game only the Narrator's voice is set here; the die is one. From decision 60 three effects of the game are set here too, because a source speaks against each, and from decision 63 its sound.

**Developer.** English only. No player meets it, so its words are not Vera's.

- **Developer mode** is a state of the app: on in a debug build, and turned on in any build by seven taps on "Version". Its switch is the first row of the screen, and turns it off again.
- While it is on, the screen opens from two places: a "Developer" row in Settings, and at the table a small "Dev" capsule under "Settings" (decided: a way from the table). There it opens as a sheet over the live table, at the medium detent, so the story stays in view above it and the seat's numbers move as the table plays. With the mode off, neither the row nor the capsule exists, and the top of the table is as §7.1 draws it.
- **Reversed (Stas, 2026-12-05: «Скрой иконку «дев мода»»):** there is no capsule at the table. Developer opens from its row in Settings only, and the top of the table is as §7.1 draws it whether the mode is on or off.

| Group | Rows |
|---|---|
| Table | host, port and the socket's state; the wire's version, the `hello` hash and whether it matches the app's; the run; "Paste a link" with its "Sit at the table", because the simulator has no camera and a developer still needs the link |
| Seat | the last `seq`; how many lines are held for their telling; the open ask's kind; faults, which opens the log of §11 |
| Relay | calls carried; how long the last one took; when the sign-in refreshes. Never a token |
| Switches | "Developer mode" (above). "Name missing art": the page's `?dev=1` of AGT-159. "Record this table" and "Share the recording" |

A recording is the seat's messages and the app's own actions (§5) in the order they came, in the form the golden script replays (§4): a moment found on the phone becomes a fixture. It holds only what the table sent this seat, so Rule 3 stands; it can hold a line not yet told, which is why the screen is the developer's and not the player's.

## 8. Type, colour, glass, motion

- **Type:** Literata through `Font.custom(_:size:relativeTo:)`, so every size follows Dynamic Type; the system font for the table's voice; sizes from the guide (narration 18/28, place 27/30, fine print 12.5/17).
- **Colour:** the guide's tokens as one asset catalog with light and dark values; the map's paper, pencil and ink tokens only on the Map page.
- **Glass:** the system's regular glass (`glassEffect(.regular)`), untinted, on the bar, the top and the dock, and on the die's tile for the seconds it stands (decision 61), and nowhere else; the chosen tab is a soft `fill-2` capsule inside the bar's glass. Decision 20 picked clear glass and a glass lens for the chosen tab; on a real iPhone the clear glass over the light paper dimmed itself to grey and glass on glass drew darker still, which the simulator does not show, so app #41 (2026-12-05, Stas: «Почему не clear glass а вот это странное серое») built the regular glass and the fill. The story's paper stays bare: the page's ambient washes are not brought over (decision 21), and glass is never laid behind the story; the story and «Лист» are paper. The pages run edge to edge under the bars (app #42): the story scrolls under the glass with the system's soft edge and the first place's picture rises to the top of the screen, so no paper fade sits under the top bar. Under Reduce Transparency the glass becomes solid paper with a hairline (the guide's `glass-solid`). Not built for now (decision 30): the party's map behind the story, blurred or at about a tenth of its strength; it stays drawn on the canvas's Glass page.
- **Motion:** the story's page glides in 0.45 s, slow at both ends, once for each paragraph, and its words fade in over 0.28 s each (decision 46); any other new row fades in over 0.2 s; under Reduce Motion it only fades, the parallax is off and the map piece appears without drawing in.
- **Haptics:** one light impact when a question opens for the player; nothing on others' turns. Decision 59 adds four moments (§8.1).
- **Sound:** short sounds of real things, and a few notes of a double bass when a chapter opens (§8.2).

### 8.1 The answer to a hand

Added 2026-12-28 (decisions 54 to 62). The app waits and tells well: the pen, the bars, the rings, the page that stands still. It answers least where the player does something: a press, a roll, a blow taken, a signature. Six small answers, each tried on a [moving page](https://claude.ai/artifact/TTRkNCvR8e7xWyfU2D2NTG) beside what the app does today. For all six:

- **Nothing the player can do waits for them.** A tap counts from its first frame, and what the table sends is applied as it comes.
- **They show what is already true.** No motion hints at a result before the table has told it, and none can change one (Rules 3 and 4).
- **They need nothing new from the table.** The data is on the wire today.
- **What was told before the phone caught up** is simply there: no die, no moving bar, no vibration.
- **The times written here are those of "medium".** The app is set to "fast", which halves them (decision 62): the player's own die turns for 0.4 s.

**A press** (decision 54). Every button the app draws itself uses the `plain` style, so a finger gets the system's dimming and nothing else. (Settings is the system's own list and keeps its look.)

- **One style for all of them,** `PressStyle` in `TableUI`. As the finger lands, the button shrinks to 0.97 and its ground goes one step darker (`fill` to `fill-2`; an outline or `accent` takes a tenth of `ink`), within 0.08 s. Lifted, it returns on the field's spring (response 0.33, damping 0.9). The shortest tap still shows for 0.1 s.
- **Rows of a list only darken** (People, «Лист», the bag, "What else"), and so do the bar's four tabs: a row that shrinks pulls its edges out of line with its neighbours.
- **Round glass buttons** (leave, Settings) take the system's own interactive glass.
- **When it acts** does not change: on lifting, and a finger that slides off sends nothing.
- **Reduce Motion:** the ground darkens, nothing shrinks. The Mac's menu keeps the system's look.

**The die** (decision 55; the wireframe d20 is decision 5, and the build has only its number).

- **It turns for 0.8 s and stops on a face,** slowing all the way, and that face takes the accent and the number in Literata 38. It stands for 1 s more and melts. The tile is 176, against 120 today.
- **A tap on the tile stops it at once** on the same number; a second tap clears it. Nothing else on the screen is covered from touch.
- **The hero's own line waits for it.** Today "Bren rolls an attack roll vs wolf 3: 1d20 (9) = 14, hit." stands in the story while the number is still on the stage, and a turning die would come after its own answer. The line comes up when the die has stopped.
- **The number is the engine's,** in hand before the first turn. The turning is the same for every number, and the other faces carry none, so nothing is hinted or made up. A 20 and a 1 stop as any other.
- **Two d20s** (advantage, disadvantage) turn side by side, 128 each. When they stop, the one that counts takes the accent and the other goes to `ink-3`; the wire marks it (`kept`).
- **Reduce Motion:** the die stands on its face from the start, for 1.4 s.

**The die's tile** (decision 61). Today the number pops in on regular glass, and over flat paper that reads as a white card.

- **It is the dock's own glass,** regular and untinted, with corners of 40. The story's letters blur under it and bend at its rim, which is what shows it is glass. The die and its number stay flat ink on top.
- **It tears off the dock.** A drop swells at the middle of the dock's top edge, lets go and rises to the middle of the page, growing to 176 on the way. The spring has a response of 0.52 and a damping of 0.8, so it is loose by about 0.2 s and still by about 0.5 s. The die shows inside it from the moment it lets go.
- **It adds no wait.** The die turns from the first frame, so the rise is part of the 0.8 s. At "at once" (below) the tile fades in at its place with the die on its face, and both fade out there.
- **It melts where it stands,** the die with its glass, in 0.28 s, once the second has passed or on the second tap; it shrinks by a twelfth as it goes. That is the system's `materialize`, played back. A new roll that comes meanwhile starts its own tile from the dock.
- **One tile for two d20s,** as high and wider.
- **The dock does not wait for it.** It folds, opens and takes taps as ever; the drop leaves from its top edge as it stands at that moment, on every page.
- **Built from the system's glass:** the dock and the tile share one `GlassEffectContainer`, each with its `glassEffectID`; the bar of four stays out of it, or the two would melt together at rest. The system joins shapes only when they stand within the container's spacing, so the tile is put in at the dock's edge and then moved.
- **If the phone tears it badly,** the tile comes up in place with the system's `materialize`, the second choice on the card, and Stas sees both on his iPhone before it stays. A browser cannot draw this glass, so the [page](https://claude.ai/artifact/TTRkNCvR8e7xWyfU2D2NTG) only comes close.
- **Reduce Motion:** the tile fades in and out at its place. **Reduce Transparency:** solid paper with a hairline, as the dock, and it fades too.

**The hero's health** (decision 56). The bar and "17 of 20" jump, and they jump while the eye is on the story.

- **A blow:** the bar shortens at once and the lost part stays, in `harm` at two fifths, for half a second, then drains in 0.4 s. The number rolls down (the system's numeric text transition, 0.34 s). For that second the bar has two colours, the one exception to decision 40.
- **A healing:** the bar fills in 0.5 s and the number rolls up. The turn to red or green at half fades over 0.3 s.
- **It moves after the last word** of what was told, with the moves and the vibration (§7.2). Today the bar changes when the table's frame lands, which can be while the pen is still writing the blow.
- **Reduce Motion:** bar and number change at once; the lost part stands half a second and fades.

**"End turn"** (decision 57). It is equally quiet all turn, so the player checks the list to see whether something is left.

- **It fills with `accent`** over 0.35 s once the main move is made and the dock has no line to offer: no strike still open, nobody hurt to heal. Until then it is the quiet half of decision 19, and it neither moves nor grows.
- **Not "when nothing is left at all".** The moving page said that, and in play it hardly ever comes: in the 12 such moments of the recorded fights the Bonus Action was unspent every time, and Second Wind, Action Surge and a potion stood in "What else". By the dock's own lines it fills in 9 of the 12.
- **The told line agrees with it.** "You still have time for something small." stands only over a line the dock offers; with none, the line is "Your main move this turn is made." alone. Vera read the longer line beside the filled button as two answers at once: "The sentence offers me a choice, the colour has made it already" (§16).
- **What it costs:** a filled button is pressed more readily, and Action Surge stands only in "What else". It was open in all 12 moments. Whether it comes forward as a line after the main move is the question §7.1 left for later, and it now weighs more.

**The arrivals book** (decision 58). The page is written by hand, and three things on it are not.

- **The strike** is drawn along the words from left to right, line after line, in 0.55 s, when the table returns the line as struck.
- **The clerk's wait:** the `feather` mark making short strokes, 0.7 s each, in place of the system's spinner, beside the same words, "The clerk is writing…". After 8 s it slows, as the three dots do (decision 38).
- **The signature:** when the table closes the book, a rule and the hero's name in the ink hand (Caveat 38) appear at the foot of the page, the name written in 0.85 s; then the title page fades in. The table has already closed the book, so a refused answer never leaves a signature.
- **Reduce Motion:** the strike and the name stand at once, the feather is still.

**Vibration** (decision 59). Four moments join the one there is.

| Moment | What the hand feels | When |
|---|---|---|
| A question opens for the player (today's) | a light impact | after the last word |
| The hero's own die stops | a medium impact | on the frame it stops |
| The hero loses Hit Points | a heavy impact | as the bar shortens |
| The Mac's code is read | the system's "success" | as the camera closes |
| The arrivals book is signed | the system's "success" | on the name's last stroke |

- **Everything else is silent:** buttons, text, others' turns and blows, a healing, a refusal.
- **One at a time.** Two within half a second are one, the heavier: a wound told last and the question after it come together.
- **One switch** for all five, on by default, "Vibrate at big moments" («Вибрация в важные моменты»). A Mac has none.
- **The die and the wound are the ones to watch.** The yard's recorded fight has five rolls of his and four wounds. If it tires the hand in a real game, these two go first.

**What can be turned off** (decision 60). Where a source speaks against an effect, the player can turn it off in Settings, by a switch or by the slider "Animation speed" (decision 62). Three of the six have one against them (§15). The rows make a group of their own, "In the game" («В игре»):

| Row | What it does | Against it |
|---|---|---|
| "Vibrate at big moments" (on) | All five vibrations or none | Tiresome when frequent (Apple) |
| "Animation speed": slow, medium, fast (set), at once | One pace for everything in this section that moves, below. A die under the slider turns at the chosen pace and always stops on the same face, since the app has no random number (Rule 4) | Do not make people wait for an animation (Apple) |
| "Light up "End turn" in a fight" (on) | Off, the button and the told line are as decisions 19 and 32 have them | A touch by mistake (decision 19), and Vera's "the colour has made it already" |

- **Each applies at once** and is kept on the phone, as the other rows are. The slider hides under Reduce Motion, where nothing moves already.
- **What the speed sets:** the die's turn and its tile, the health line, "End turn" filling, the book's strike and name, and the portrait giving way to the arrow (decision 52). "Slow" doubles the times written here and "fast" halves them, so the die turns for 1.6 s, 0.8 s or 0.4 s; "at once" is the app as it is under Reduce Motion. The arrow's present time is its "fast" one: it is built and accepted, so nothing changes there until the player moves the slider.
- **What it leaves alone:** the press, which is the answer itself; the story's words and page, which have "Text speed"; the signs that someone is thinking or loading, which move while there is something to wait for; the system's own sheets and tabs; and the time a thing stands to be read, such as the die's second.
- **No row for the other three.** Apple's guide asks for the press, and nothing found speaks against the health line or the book, which a player sees once a hero.
- **The rule holds from here on:** an effect that comes with a source against it comes with its row in Settings.

**In order,** each its own `app:` PR and a row in nat20-table's `tasks/` once this is accepted: the press; the health line; the die with "Animation speed", which from then on sets the health line and the field too; "End turn" with its switch; the arrivals book; the vibrations last, since three of them hang on the others.

**Beside them, not decided:** votes that arrive on a card one by one, late pictures that fade in, the scanner's corners closing on the code.

### 8.2 Sound

Added 2026-12-28 (decisions 63 to 67). The app makes no sound today. From here on, what happens is told by things: paper, wood, iron, glass. A double bass is heard in two places only, «совсем чуть-чуть». Every sound can be played, and a short scene with all of them, on a [page](https://claude.ai/artifact/FETbdy5MD9DQkh6inNceAN).

| Moment | What sounds | When |
|---|---|---|
| A new chapter | A sheet of paper turns, then the day theme (3.7 s) or the night theme (4.6 s) on the bass | The paper as the chapter page comes (§7.2), the theme half a second later |
| The turn comes to the player | Knuckles on the table, twice | With the light vibration, after the last word |
| The hero's own die | Bone rolls over wood | While it turns; the last knock is on the frame it stops |
| It worked | A bolt slides home and the steel sings | With the hero's own line, as the die has stopped |
| It did not | A heavy thud on the floor | The same |
| The hero loses Hit Points | A dull blow | As the bar shortens |
| The hero gets Hit Points back | One vial rings, and a breath goes out | As the bar fills |
| The arrivals book is signed | A pen stroke, the book shuts, one low note of the bass | The stroke as the name is written, the note after the book |

- **Everything else is silent:** buttons, tabs, votes, refusals, others' rolls, turns and blows. A thing that sounds for everybody tells the player nothing.
- **The theme plays to its end,** over the place's picture and the Narrator's first lines. As accepted on 2026-12-28 it filled the wait for his first line and faded at his first word. The build found no such wait: the table names a new place 11.5 to 22 s before it tells it (nine places in two recorded games of Stas's), but the app holds the place back until the telling has come, so that what was told before stays on the page before (§7.2). By the first rule the theme would never have been heard. The chapter page stands from half a second to a second and a half, so the bass and the words meet for two to four seconds, once a chapter. If the player leaves the table, it fades in 0.3 s. Not taken: the theme as the table names the place, with nothing on the screen yet that it could belong to.
- **The bass answers no roll, wound or healing.** It says where and when, never how it went.
- **A turn knocks once.** In a fight the table asks again after each thing the hero does (19 and 20 times in those two games), and a second knock in the same turn would call a player who is already there. A question that follows the player's own tap at once, such as a target to pick, does not knock either. That leaves 29 and 42 knocks in about 50 minutes, against 54 and 80 questions.
- **One at a time,** as the vibrations: two within half a second are one, the heavier. The die and its outcome count as one sound.
- **No sound says a thing the screen does not.** The outcome is the table's own (`hit`, `miss`, `success`, `failure`), it sounds together with the line that tells it, and never before the die has stopped (Rules 3 and 4). A 20 and a 1 sound as any other.
- **What was told before the phone caught up** is silent, as in §8.1.
- **"Animation speed" moves the die's sound with the die.** At "at once" and under Reduce Motion only its last knock is heard.
- **No sound twice in a row the same.** Each has at least three takes, the page and the die more, and each playing differs a little in pitch and loudness. The two themes get three endings each.

**The Narrator's pen** scratches one short stroke for each word he writes. It is the one sound under the text, so it is off until the player turns it on. Its volume is that of "Music" (decision 67): at zero the pen is silent too, and its switch is dimmed.

**Settings, "Sound"** («Звук»), a group after "In the game":

| Row | What it does |
|---|---|
| "Effects" (70 of 100) | The volume of everything in the table above but the bass. At zero they are silent |
| "Your turn": "Knock" (set), "Dice", "Inkwell" | Knuckles on the table; dice shaken and set down; a pen tapped twice on an inkwell |
| "It worked": "Steel" (set), "Tankards", "Coin" | The bolt and the steel; two tankards meet; a coin drops into a purse |
| "You feel better": "Breath" (set), "Vials", "Gulp" | One vial and a breath; three vials, each higher; a cork, a gulp and a breath |
| "Music" (70 of 100) | The volume of the bass and of the pen. At zero both are silent |
| "The Narrator's pen" (off) | The scratching of the pen |

- **The three choices stand in the row,** as a segmented control. A tap plays a sound and sets it, as the phone's own ringtones do; the three stay in sight, so they can be compared. Not a menu, which closes after each one, and not a page of its own for three words.
- **A slider plays a sample when it is let go:** the chosen "Your turn" for "Effects", the low note for "Music". The pen, turned on, writes four strokes.
- **Both sliders work under the phone's own volume.** Three grey lines stand in the group: "Tap a sound to hear it." under the choices, "Its volume follows "Music"." under the pen, and "When the phone is on silent, the game makes no sound." at the foot, left out on a Mac, which has no such switch.
- **Each is kept on the phone** and applies from the next sound.

**How it plays.** The audio session is `ambient`: the silent switch silences the game, the player's own music goes on, and nothing plays in the background. While another app plays (`secondaryAudioShouldBeSilencedHint`), the bass and the pen step aside and the effects stay. The system's short-sound service cannot be used: it has no volume, and we have two. So one player in `TableUI` holds two mixers, effects and music, with the files loaded when the table opens. A Mac has no audio session and plays as it is.

**What it needs from the table:** `SeatPlace` gains an optional `daylight`, `day` or `night`. The table has the value already and picks the place's picture by it (`daylight_of`): night and the small hours are night, everything else and a run with no world clock is day. So the evening has the day theme, as it has the day picture. A table that does not send it gets the day theme. Night falling in the middle of a scene plays nothing.

**Where the files come from, and where they may lie.**

- **The things** were made with ElevenLabs Sound Effects v3 through fal. Its [terms](https://elevenlabs.io/sound-effects-terms) allow them inside a game, sold too where the plan allows commercial use, and forbid making them available "as isolated audio files or samples". This repository is public and MIT, so **they never go into it.**
- **The bass** is cut from solos of Stable Audio 3 Medium. Stability says that whoever generates the sound owns it, free under a million dollars of revenue a year ([its comparison](https://stability.ai/explainers/stable-audio-vs-competitors-licensing-export-rights-and-self-hosting-compared)). It could lie here, and is kept with the rest for one path.
- **All of it lies in a private repository,** with a list that names each file's model, prompt and date. We read those terms as holding for sounds made through fal as well. The build copies the files into the app. A build without them, such as CI's or a stranger's, is silent and otherwise the same; a release stops if one is missing.
- **Not taken:** making the things again with an open model or with a microphone, which would let them lie here in the open. Stas picked these by ear.
- nat20-table's Rule 7 names no source for sound yet. It gets a line before the first file goes into a build.

**In order,** each its own PR and a row in nat20-table's `tasks/` once this is accepted: `table:` `daylight` with a recording; `app:` the player, the effects and the group in Settings; `app:` the two themes and the closing note; `app:` the pen. The further takes are made before the second.

**The ones to watch:** the knock, by far the most frequent, and the steel, which has to stay a pleasure on the tenth hit. If a real game tires the ear, the knock stays in fights only (11 in each of those games).

## 9. Words

No new sentence at the table. The bar uses the four existing page words; People uses `PEOPLE_WORDS`; the map uses the lines of party-map-design.md §6.3; the app's own lines (`Words.swift`: connection, version, leave) are unchanged. A picture that fails to load shows its `shows` line in italics in its place. A change to this section goes to Vera first.

The screens before the table (§7.6) add these lines, in English here; the Russian ones come with the PR and go to Vera again:

- "The storyteller and your companions are played by ChatGPT, on your own ChatGPT Plus or Pro plan. The game itself costs nothing more." Cut for the phone from the signed-out line of nat20-table's sign-in design §7, drafted there after Vera's read.
- "Playing on your ChatGPT plan." From the same table.
- "Start the game on your Mac and scan the round code it shows.", "Scan the code", "Point the camera at your Mac's screen.", "Fine Print needs the camera to read the code on your Mac.", "Allow the camera". Vera read them with the spec (its §11); the first line and the camera's line changed after her read. Gone from the player's screens: "Link to the table", "Paste", "That is not a link to a table. Copy it again on the Mac."
- "Legend", the folded legend's button (§7.4).
- "How much of your plan is left", "Settings", "Done", "Reading", "Appearance", "As on the phone", "Light", "Dark", "Vibrate when it is your turn", "About", "Version", "Credits and licences". With decisions 59 and 60 the switch reads "Vibrate at big moments" («Вибрация в важные моменты») and stands under "In the game" («В игре») with "Animation speed" («Скорость анимаций»), its stops "slow", "medium", "fast" and "at once" («медленно», «средне», «быстро», «сразу»), and "Light up "End turn" in a fight" («Подсветка «Закончить ход» в бою»).
- Of the group "Sound" («Звук»; decisions 63 to 67): "Effects" («Эффекты»); "Your turn" («Твой ход») with "Knock", "Dice", "Inkwell" («Стук», «Кубики», «Чернильница»); "It worked" («Получилось») with "Steel", "Tankards", "Coin" («Сталь», «Кружки», «Монета»); "You feel better" («Полегчало») with "Breath", "Vials", "Gulp" («Выдох», «Склянки», «Глоток»); "Tap a sound to hear it." («Нажми, чтобы послушать.»); "Music" («Музыка»); "The Narrator's pen" («Перо Рассказчика») with "Its volume follows "Music"." («Громкость как у «Музыки».»); "When the phone is on silent, the game makes no sound." («Когда телефон в беззвучном режиме, игра молчит.»). Not "Things" («Вещи»), the word used while the sounds were picked: in the game that is what the hero carries, and Vera read it as luggage (§16).

The marks these screens use that the guide's 16 lack (settings, the code to scan, a link that leaves the app, a row's arrow, the check, the developer capsule's) join the guide first. The six the fight turn adds (`sword`, `sparkles`, `hand`, `hourglass`, `ellipsis`, `handshake`) joined it on 2026-12-05. The fight turn adds no sentence: "walk", "another target", "What else", "End turn" and the cost words are the table's own, now set apart instead of joined into one label. Decisions 32 to 35 add two marks, `book-open` for "Turn the page" and `dice-5` for "what was rolled", which join the guide first, and these words, which are the table's and were read by Vera (§16): the told line after the main move, the two reasons "Used up; it comes back after a rest." and "Too far to walk this turn.", "unconscious", "Turn the page" and "what was rolled". The ChatGPT mark is not one of ours and is bundled as OpenAI provides it (§7.6).

Decision 38 adds the `feather` mark, which joins the guide first, and these words, read by Vera (§16): "is thinking" («думает»; the table's `thinking` line, split so the name stands apart), "The Narrator" with "is thinking" («Рассказчик думает», the table's `dm_thinking` line split the same way), "Not your turn yet" («Пока не твой ход») and the stop line of §11. Decision 39 adds no word: the health line is the hero's name and the app's own "17 of 20" («17 из 20»), which the sheet already shows, and "Health" («Здоровье») is only read out by VoiceOver. `heart` joins the marks, in the guide first.

**Russian says «ты»** (Stas, 2026-12-05, decision 36: «Везде ты, прочь условности»). Every Russian line the player reads addresses them as «ты»: the table's own words (the turn pill «твой ход», the refusals, the road's lines), the app's lines in `Words.swift` (sign-in, the code to scan, the camera, Settings) and the field, which he had already moved to «ты» the same day. Before this the table's words said «вы» in about 25 lines and the field alone said «ты», and Vera heard the switch at once. A line that needs no address keeps none, so a past tense never has to guess the player's gender: «Главное дело этого хода сделано.» English has one form and does not change. The lines change with the PRs that touch them, a `table:` change for the table's words, and the reworded ones go to Vera.

## 10. Rules 3 and 4

- **Rule 3.** Unchanged at the wire: the seat's events are made for this seat's viewer by the table, and the app has no other source. What moves to Swift is the order of the telling (held lines, untold deaths), which is a display rule and is held by the goldens of §12. A held line waits for the narration that covers it, or for the table's `unnarrated`, or for the table's next question; the page's two releases are ported with the hold, each with its own recording. What stays structural on the table: an untold map piece and the portrait of a person not yet met are never served by the art route (§5; the page's own files are the exception named there, until the WebView leaves).
- **Rule 4.** The die and the roll token show the engine's roll by id. The app has no random number and no way to send a result.

## 11. When things fail

| What | The player sees |
|---|---|
| The Mac is unreachable | The existing relay notice; the last screen stays readable; `resume` with the last `seq` on return brings what was missed |
| The table is newer than the app | The existing version line, and nothing half-drawn |
| A new place's drawing fails to load, or the place has none | The chapter page without it: the name, the hairline and the `look`; the hold is the same |
| A picture, plan or portrait fails to load | Its `shows` line, or the title page, or the name alone; never an empty frame, and no lone initial (Vera read a foe's initial as a word) |
| A message the app cannot decode | An unknown kind is skipped, as the wire's rule says. A known kind that fails to decode or to apply is a fault of the wire, and nothing after it is applied: skipping it could lose a question for good, since `resume` from a later `seq` would never bring it back. The app keeps the last `seq` that applied, leaves the screen as it was and shows the existing version line ("The table on the Mac is newer than this app. Update Fine Print."); the fault is logged with its `seq` |
| A model's wait fails because the player's ChatGPT subscription reached its limit | The game stops, as the table already decides (stop kind `usage_limit`). The waiting row closes and the table's own note stands in the story, plain, with no face, because a subscription in Torva's mouth broke the story for Vera: "The game has stopped: your ChatGPT subscription has reached its limit, and there is no word on when you can play again." («Игра остановилась: твоя подписка ChatGPT дошла до лимита, а когда снова можно будет играть, не сказано.»), or, when ChatGPT sent a reset time, "… You can play again at 21:40." The dock holds one button, "Leave the table". The words are the table's end reason (nat20-table `words.rs`, `ended_ru`), reworded there; nothing is promised about the evening being kept, because nothing resumes a stopped game yet |
| The app is killed mid-scene | `resume {seq: 0}`: the table sends the run again and the reducer rebuilds the screen; typed text is lost, nothing told is |

## 12. Exit rows

| Row | Lowest layer that tests it |
|---|---|
| From the same recorded seat messages the Swift reducer builds the same screens as the page's reducer, for everything the page draws today: Mill s1 and s3, one road card, a death once told, a card decided | Test with no model, SwiftPM, against goldens written by nat20-table |
| What only the phone draws (§4, Swift first) is right on the table's recording of it: the green reopened on the picture of what the party did, the bridge's ink struck and rewritten | Test with no model, SwiftPM (the fields asserted by name on that recording; no golden) |
| Never ahead of the telling: another creature's engine line, a death and a map line each appear in the screen only after the narration that covers them | Test with no model, SwiftPM (the same goldens, cut at the message before the narration) |
| Never stuck behind a telling that did not come: held engine lines are shown when the table says the narration failed (`unnarrated`) and when the table asks the player, as `reduce.ts` releases them today | Test with no model, SwiftPM (a recording of each release) |
| Every recorded message decodes; an unknown event kind is skipped and the next message still applies; a known kind that does not decode stops the screen on the version line and `seq` does not move | Test with no model, SwiftPM |
| The golden files in nat20-app match the table commit they name | Test with no model, the script's check in nat20-table CI |
| Each page matches the prototype in light and dark, English and Russian, at default and largest text, with Reduce Motion | Simulator tour pictures in the PR, by a person |
| §8.1: the hero's own line, the health line's change and each vibration come after the die or the last word they wait for; nothing of what was told before the phone caught up moves or vibrates; two vibrations within half a second are one | Test with no model, SwiftPM (recorded fights, the pen's clock) |
| §8.1: "End turn" fills exactly when the main move is made and the dock has no line, and the told line is then its first sentence | Test with no model, SwiftPM (the recorded fights: 9 of 12 moments) |
| §8.1: a tap lands the die, and Reduce Motion and "at once" still all that the speed sets | UI test on the simulator, and a recording in the PR |
| §8.1: the die's tile leaves the dock as one glass, in light and dark, and the dock and the bar stay apart at rest | A person: Stas, on his iPhone; the simulator does not draw the glass as the phone does |
| §8.1: five vibrations do not tire the hand over a fight | A person: Stas, on his iPhone |
| §8.2: each sound comes with its moment and not before it; a turn knocks once; nothing told before the phone caught up sounds; two within half a second are one | Test with no model, SwiftPM (the same recorded fights and clock; the player is a list) |
| §8.2: the day theme by day, the night theme by night, and neither while another app plays | Test with no model, SwiftPM |
| §8.2: a missing file is silence, and a release with one missing stops | Test with no model, SwiftPM, and the release script |
| §8.2: the silent switch silences the game, the player's own music goes on, and both sliders and all nine choices do what they say | A person: Stas, on his iPhone; the simulator has no switch |
| §8.2: the sounds do not tire the ear over a game | A person: Stas, on his iPhone |
| Vera gets through a scene's worth of screens alone | Vera (subagent), then a person |
| Stas plays Mill s1 and s3 on his iPhone on the native table | A person |

## 13. The Mac, and what waits

Not designed here. `TableUI` is shared; on a wide window Story keeps its reading width and a second page sits beside it (Who's where by default), as CON-31 intended. The layout is drawn with CON-39.

Also not here, and possible only now that the table is native: the Dynamic Island and Lock Screen Live Activity for "your turn", and the "Whose turn?" snippet, as the Glass Table iPhone prototype drew them. No row until Stas asks.

## 14. PRs, in order (rows only after acceptance)

Before PR 1, two `table:` PRs (Stas's decisions of 2026-12-04, §15): the pause leaves the table (the seat wire's `pause`, the `paused` prompt, the page's paused dock, the lines that ask for `/pause`), so no golden holds it; and the game shows the table's link as a QR code where it starts, beside copying it as today (a QR library under a permissive licence, Rule 7).

1. `table:` the lens, labels and sheet rules moved out of `page/app.ts` into a pure module; the golden screens script and its check; the art route; the `hello` hash over event bodies.
2. `app:` the `Seat` module: socket, messages, events, prompts, with the recordings as fixtures.
3. `app:` the `Screen` module: the reducer in Swift, green against the goldens.
4. `app:` theme, fonts, marks, the frame (pager, bar, top, dock) and a plain story; sign-in, the table link with its scanner, and Settings (§7.6). The WebView leaves the app here, after CON-37 (§6).
5. `app:` the picture book in the story: opener, title page, drop cap, meetings, card picture, roll token, die.
6. `app:` Who's where; `table:` `frame_ft` on plan records and `plan_frame_ft` on `SeatPlace`.
7. `app:` People, the person card, «Лист».
8. `app:` Map (this is MAP-40's PR 4).
9. `app:` developer mode, its screen with "Paste a link", the capsule at the table and the recording (§7.6); it needs PR 3 and nothing else. Until it lands, a debug build keeps today's pasted link for the simulator.

PRs 1 to 4 wait on nothing. PR 5 needs the picture pick and `SeatPlace` with `id`, `time`, `look`, `focus` and `shows` (AGT-159 with §5's addition; on main it is still `{name, plate, plan}`), PR 6 the place records' client half (MAP-39), PR 8 the seat's `map` (MAP-40 PR 3).

From PR 5 on, a feature that needs new data is a `table:` PR that sends it with a recording, then the `app:` PR; the page gets none of it (§4).

The registries rows CON-28 to CON-31, written for the page, would be rewritten for nat20-app.

## 15. Decisions (Stas, 2026-12-04)

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 1 | Who makes the screen? | The phone: the reducer is ported to Swift | The table |
| 2 | Variant 4b, the agent loop on the device (rejected by 0105) | The port to Swift, which 4b would need; 4b itself stays its own decision (§4) | The table, unless 4b was meant for this milestone |
| 3 | One bottom bar with four pages in place of the top switch, the dots and the hint | Yes | Yes |
| 4 | The WebView leaves the app once the native table has played a scene on the phone | Yes | Yes |
| 5 | The die | Wireframe only | Wireframe first, chrome later |
| 6 | A face only once met on the People page | Yes | Yes |
| 7 | Three existing lines Vera stumbled on ("Roll no. 11", "What else", "You can get here this turn") | Left as they are here; to the tone guide | The same |
Decided later the same day, on the prototype, on the product spec (`docs/picture-book-spec.md` §9) and, rows 15 and 16, on the system design (`docs/picture-book-system-design.md`):

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 8 | The screens before the table (§7.6) | The link only after the sign-in; Settings in three groups and no more; a "Dev" capsule at the table while developer mode is on; the ChatGPT mark as OpenAI provides it, and it does not block: words alone until OpenAI says yes | The same |
| 9 | Pause | None anywhere: no control, no command, no paused state | Drop the control, keep the wire's pause for a table paused from the Mac |
| 10 | The table link | A QR code on the Mac and a scanner in the app; pasting moves to the developer screen | Keep the pasted link until a deployed table server |
| 11 | The map's legend | Open on the first look, folded into "Legend" after | Always shown, as party-map-design.md §6.1 has it |
| 12 | The dock with no question open; replaced by rows 38 and 39 | One line: the portrait and its health | Not drawn; raised by the layout read of the prototype |
| 13 | The dock's layout, from four on the prototype | Moves first: each move a whole line, the field under them, and its other states as drawn (§7.1) | The same |
| 14 | A reaction in that layout | The reaction on offer is filled with the accent | No fill: two lines of one weight, so the dock does not lean on "yes" |
| 15 | Which reducer gets a new screen feature first | Swift, and the page is frozen: its reducer is the oracle for the port only (§4) | The same (the system design had first written TypeScript first) |
| 16 | When the WebView leaves the app; replaces row 4 | In PR 4, with no switch: Stas plays the 4a exit (CON-37) on today's app first (§6) | The same |

Decided on 2026-12-05, after a fight played on the phone, from three drawn on the prototype's Fight dock page:

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 17 | The fight turn's moves; replaces the tiles of row 13's states | Lines with a mark: the kind of move as a mark, the name with its cost, the target's face and name at the right (§7.1) | The same |
| 18 | The moves while the player types | They fold away; the portrait (gone since row 39), the field and Send stay, and the moves return when the keyboard goes | The same |
| 19 | "End turn" | A quiet half beside "What else", not a bold line of the full width | The same, with the risk named: a half beside another is easier to touch by mistake |


Decided on 2026-12-05, on the canvas's Glass and Scene opening pages:

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 20 | The bars' glass, which read as white card on flat paper | Clear glass, with a fade under the top bar and the chosen tab as a lens; built as regular glass with a filled tab and no fade after the phone (app #41, #42; §8) | The page's washes brought back under regular glass |
| 21 | The page's ambient washes under the story | None | Bring them over |
| 22 | How a new place opens, and how its pictures load | The page turns: a chapter page held until the pictures are in, then the whole scene («дает вайбы новой главы») (§7.2) | The picture developing in place, with nothing held |
| 23 | The chapter page's ornament, from six directions | "1 + 3": the place's drawing from the party's map, and a new drawing in the Dead Man's hand where the map has none | The map's drawing, with the surveyor's sign where there is none |
| 24 | Does a drawing made for the page go onto the map, and count against a place's three entries? | Not now: «иногда картинки это просто картинки» | Onto the map first, under its cap (Zoya) |
| 25 | The mill's four places | The dog until the party has met the goblins and their wolves, then the wolf on all of them | The dog as the map has it, the wolf only after the yard fight |
| 26 | A stretch of road, which is no one place | The drawing of the next town, or of the nearest marked place | No drawing |
| 27 | Wendford green once the company has left a man in the stocks | The Dead Man's well still | The same |
| 28 | Saltmouth | The gull, and both drawings of it, as with the dog and the wolf: the quiet one at the first opening, the squawking one at every later opening | The quiet gull alone |
| 29 | The drawing's colour, which did not match the page | Repainted in the page's inks (§7.2) | The same |
| 30 | The party's map behind the story (Stas's own idea), and a developer switch to try it on the phone | Not for now: «Пока фон не делаем» | The switch, to look at it on the phone |

Decided on 2026-12-05, on a shot of the built Table link screen («поменяем дизайн что-бы он был зааалайнен с тек как должна выглядеть новая глава»), from three drawn on the canvas's Scene opening page:

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 31 | Table link and Sign in, to match the chapter page | T2: the book's title page in the chapter page's layout, with the company's quill over the name and the button at the foot (§7.6) | The same |

Decided on 2026-12-05, after a first-time player's first fight on the phone («Все да» to the four recommendations), from the options drawn on the canvas's Fight dock page:

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 32 | The dock's line about spent moves («Куда делись силы и заряды?») | One told line and no list; the closed moves stay in "What else", each with its true reason (§7.1) | The same |
| 33 | When the dock shows quick moves («не понятно зачем нужно зелье лечения») | A line needs a reason: healing only for someone hurt, the reason and what is left on the line; nobody hurt, no lines (§7.1) | The same |
| 34 | A new place came before the last lines were read | The reader turns the page: "Turn the page" in the dock, the new place held until the tap (§7.2) | The same |
| 35 | "Roll no. 11" under the told lines («особенного смысла их показывать я не вижу») | Folded into one quiet line, "what was rolled", which opens the same fine print (§7.2) | The same |
| 36 | How the Russian words address the player: the field said «ты», everything else «вы» | «Ты» everywhere, the table's words and the app's (§9) | The same |

Decided on 2026-12-23, after the mill yard's first round on the phone, from three drawn on the canvas's Go menu page:

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 37 | The "Go" pick: each foe twice, the feet in the label, "Back" last | Why first, then where: up to six purposes, then the places with their reach on one line each; back at the top left of every pick (§7.1). The map as the menu waits until Who's where draws every place reliably | A grouped list now, the map as the menu behind a "On the map" button |

**Kept under decision 37: "Behind something"** (Stas, 2026-12-24: «оставим даже с учетом того что у нас нет механики укрытия, но это POI и мы можем двигаться по ним»). It reads as shelter: Vera chose it "to hide from the archer". The engine has no cover yet (milestone "Walls and cover" in nat20-table), so a hero behind the trough is hit as easily as one in the open. The props stay as places to go to, and the purpose keeps its name. Until cover exists the Narrator should not tell a prop as having stopped a blow or an arrow, because the engine did not (acceptance 3: no narration contradicts engine state). Not built: today's fight prompt lets a miss belong to the place, and changing it is left open in nat20-table CON-111. Leaving it out until cover was recommended and taken for a night, then reversed by Stas.

Decided on 2026-12-25, from the boards of the canvas's Thinking page, after his phone showed his own face beside «Торва думает» and nothing moving:

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 38 | How the screen shows who is thinking | Both places. In the story, the line that is coming opens where it will stand: face, name and three dots, the Narrator's with the quill for a face and then at the end of his words as they come. In the dock, the whole table: the quill and every companion's face, a ring on each one thinking, and "Not your turn yet" (§7.1, §7.2) | The story alone; the dock's row joined it when Stas asked whether several think at once |
| 39 | The hero's portrait and health in the dock | The portrait goes. Health is the dock's first line, by Apple's guidelines: the name, a heart, the system's gauge, "17 of 20", and the line opens «Лист» (§7.1) | An upright bar in the story's right margin (his idea), until he asked for the guidelines |
| 40 | The bar's colour, and whether it has segments | One colour at a time, turning at half, where the table says "bloodied"; one unbroken bar (§7.1) | The same |

Decided on 2026-12-25, after the mill's yard told a round faster than he could read it, from seven ways drawn up in words (the page waits, one line a tap, fewer and larger tellings, a recap over the moves, a stop before the fight, the fight on the plan, a round told once):

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 41 | The story ran to its foot at every new line («выглядит это как чат») | The page waits at the first unread line; "Read on" in the dock turns it, and his moves do not cover what he has not read (§7.1, §7.2) | The same |
| 42 | A fight that begins at once | A stop before every fight: who is against you, where they stand, who begins; the first turn shows after his tap (§7.2) | The same |
| 43 | The fight shown on the plan, with one caption that changes | With the rework of Who's where, before v1 closes: «а 6 вместе с переработкой плана которую мы запланировали до закрытия v1» | The same |

From 2026-12-25, after three drawings of his own talk with the reeve (A, the companions at the right edge, which he asked to see; B, only the player at the right; C, the companions shifted by 48 with the face in front), and then held against Apple's guide and what is written about chats, as he asked:

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 44 | Which side each speaker stands on | B, as in a messenger: the player's own words at the right, everyone else at the left (§7.2) | C |
| 45 | Bubbles for the players («а нам нужны пузыри для игроков?») | A ground under the player's own words only (§7.2), from three drawings (none, only his, every player's); «Делаем "Пузырь только у Брена"»; built in app #108 | The same |

On 2026-12-26, after the first game with the page that waits («выглядит в целом уже лучше»), from a prototype that played his own yard fight as it was and with the pen:

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 46 | How the text comes | Word by word on top of the table's own streaming, with a smooth page and no quill at the words: «Сначала стриминг и вывод по словам через него и плавный скрол, без иконки пера»; 360 words a minute by default and a slider from 120 to no limit: «240 слов в минуту - мало. Default 360 и настройку в settings, сделай ползуком» (§7.2, §7.6). The page moves once a paragraph and not at every line, which the project's coordinator chose for him; built in app #111 | The pen at 240 with the quill, and the streaming after it |

And the same morning, from the next game, on build 152:

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 47 | «А почему тут лесенка и сообщения не выровнены?», «Портреты разного размера еще» | One size of face, 28, in every line, and one edge at the left; the larger face at a first meeting is gone (§7.2); built in app #118 | No options drawn: a fault he saw |

What decision 46 rests on: adults read fiction in English at about 260 words a minute ([Brysbaert 2019](https://doi.org/10.1016/j.jml.2019.104047)), so 360 is a little ahead of most readers and the pen is not what they wait for. In four games of the Mill a pen at 240 always ended before Stas answered. In a small study of a page that turned itself, readers stopped while it moved, which speaks for one move a paragraph.

What the check of decisions 44 and 45 found: Apple says nothing about sides, but its guide reads an indent as "subordinate" ([Layout](https://developer.apple.com/design/human-interface-guidelines/layout)), which speaks against C. A study of 33 people found that the same message on the user's side was taken for the user's own ([UIST 2026](https://dl.acm.org/doi/full/10.1145/3830397.3841880)), which speaks against A, and Vera did the same for a second with Kit's words. Not found: a story app that sets words at the right without a bubble, which is where decision 45 comes from.

On 2026-12-26, from a photo of his own screen («кнопка отправить съедает очень много вертикального пространства»), after references and three drawings (the arrow beside the grey field, inside the glass, on a row of its own):

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 48 | Where Send stands while the player types | A round arrow inside the field, at its last line; the glass itself is the field (§7.1) | The same |

What decision 48 rests on: Apple asks for a touch area of at least 44 by 44 and allows a mark or a word ([Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)); it has no rule on the place. Telegram's iPhone app keeps a send button of 40 inside the field at the bottom right corner ([source](https://github.com/TelegramMessenger/Telegram-iOS/blob/master/submodules/TelegramUI/Components/Chat/ChatTextInputPanelNode/Sources/ChatTextInputPanelNode.swift)); Signal and Element X keep theirs beside the field, at its bottom edge. WhatsApp's beta of 2026-12-18 made the whole bar one glass field and put its buttons on a row under the words ([WABetaInfo](https://wabetainfo.com/whatsapp-is-rolling-out-a-redesigned-chat-bar-on-ios/)), which a dock with one button does not need. Against a mark with no word: people read 45% of unlabelled phone icons right and 78% of labelled ones ([Leung 2011](https://www.cs.ubc.ca/labs/edapt/papers/leung2011.pdf)); that study names no send arrow, and the arrivals book already has one.

The same day, once the arrow was in the field:

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 49 | How suggested moves come back (AGT-49 on the terminal table) | Always in sight, three lines above the field at an open question out of a fight; a tap fills the field and only the arrow sends (§7.1) | On request, behind a word in the field |
| 50 | What stands at the field's right while it is empty | The hero's portrait, which opens «Лист», beside the field (§7.1); his own idea, first in the arrow's corner, moved beside the same day | The same |
| 51 | When the health line stands | In a fight, and out of one while the hero is hurt; his own idea. Narrows decision 39 | The same |
| 52 | How the portrait gives way to the arrow | As Telegram's microphone does: the field pushes it off, the arrow grows from a dot (§7.1) | The same |
| 53 | What stands there while the suggested lines are late | Three bars with a glare, and the words fade in in their places (§7.1); beside it were drawn nothing and then a slide, and three dots | The same |

What decision 49 rests on: Apple lists "The input field is empty" among the circumstances in which it suggests a reply, and the chosen one goes into the field ([Smart Reply](https://developer.apple.com/documentation/uikit/adopting-smart-reply-in-your-messaging-or-email-app)). Against it: a study of 131 people writing with a model's suggestions found "a moderate decrease in text ownership" ([Dhillon et al. 2024](https://arxiv.org/abs/2402.11723)), which is why a tap fills the field and does not send.

What decision 52 rests on: his recording, and Apple's [Motion](https://developer.apple.com/design/human-interface-guidelines/motion): "don't make people wait for an animation to complete before they can do anything, especially if they have to experience the animation more than once". Against it, the same page: "In apps, generally avoid adding motion to UI interactions that occur frequently." This one plays twice a message, so it is short and holds up nothing.

What decision 53 rests on: room taken at once keeps the page from jumping ([web.dev](https://web.dev/articles/cls)), and motion that starts by itself beside other content and lasts more than five seconds needs a way to stop it ([WCAG 2.2.2](https://www.w3.org/WAI/WCAG22/Understanding/pause-stop-hide)), hence three passes. Against it: in a test with 136 people a page of grey bars felt slower (2.82 s) than a spinner (2.41 s) and than a blank page (2.29 s) ([Viget 2017](https://viget.com/articles/a-bone-to-pick-with-skeleton-screens)). So the bars are there to hold the place, not to make the wait feel short, and the first answer to the wait is to ask early.

On 2026-12-28, after a designer he knows advised a look at micro-interactions, from a [page](https://claude.ai/artifact/TTRkNCvR8e7xWyfU2D2NTG) with each one moving beside what the app does today («Все шесть»):

| # | Question | Decided | Recommended was |
|---|---|---|---|
| 54 | What a button does under a finger | One press style for every button: it shrinks and darkens as the finger lands (§8.1) | The same |
| 55 | The player's own roll, a bare number in the build | The wireframe d20 of decision 5 turns and stops on the engine's number; a tap stops it at once (§8.1) | The same |
| 56 | The health line jumps | The lost part lingers, the number rolls, after the last word (§8.1) | The same |
| 57 | "End turn" is equally quiet all turn; narrows decision 19 | It fills with the accent once the dock has nothing left to offer (§8.1) | Later: the first three only |
| 58 | The arrivals book's strike, wait and closing | The strike and the name are written, a feather in place of the spinner (§8.1) | Later: the first three only |
| 59 | One vibration in the app | Five: a question, his die, his wound, the code read, the book signed (§8.1) | Later: the first three only |
| 60 | What if a player dislikes one | «Там где есть совет против мы должны иметь возможность отлючить через настройки, это может быть слайдер продолжительности или тоггл»: a slider for the die (now one for all motion, decision 62), a switch for "End turn" beside the one for vibration (§8.1) | Not asked: his own rule |
| 61 | «А кубика мне чуть-чуть не хватает liquid glass подложки и эффекта на появления»: three grounds, three ways in and three ways out, live on the page | The dock's own glass, torn from the dock; the die and the glass melt in place (his screenshot of the page, set to «Из дока», «Тает», «Быстро»; §8.1) | The same glass and way in; back into the dock on the way out |
| 62 | What the slider in Settings sets | «Единвственной что в сеттингах настройки скорости анимации пожалайста»: one slider, "Animation speed", for every motion of ours and not for the die alone, set to "fast" (§8.1) | A slider for the die alone, set to 0.8 s |
| 63 | What the app sounds like (it was silent) | «Вещи точно да», then «Давай так вещи и контрабас» and «но контабас должен быть совсем чуть-чуть»: things tell what happens, the bass opens a chapter and closes the book (§8.2). Lute, guitar, piano and bright notes in Duolingo's manner were heard and left | Not asked: his own words. How little is «чуть-чуть» is Claude's reading |
| 64 | One volume or two | «Давай два отдельных регулятора громкости для вещей и для музыки» (§8.2) | Not asked: his own |
| 65 | One theme or more | «Можешь сделать night and day темы» (§8.2) | Not asked: his own |
| 66 | Which sound for a turn, a success and a healing, three of each on the page | Knock, steel, one vial and a breath: «Берем вот это как дефол остальное относим в settings» (his screenshot of the page; §8.2). The third is his own from the start: «для лечения сделай "одна склянка + выдох"» | Dice and tankards; his own for the healing |
| 67 | Whose volume the pen has | «Берем громность от музыки не от вещей» (§8.2) | That of the things |
| 68 | How the map shows that a creature noticed a sound | An arrow on the token's rim, pointing at it: «А. Стрелка на ободе», drawn on the yard (§7.3; nat20-table decision 0171) | An ear badge on the token: it says who, not where they look |
| 69 | What a returning player opens the app on (2026-12-29) | The story played last as the page, the others as lines under it: «Последняя история», the canvas's page "Lobby", board A (spec §5.3a; nat20-table `docs/design/your-stories-design.md`) | See decision 0175 there |
| 70 | Who's where as a small model of the place (2026-12-30 to 2027-01-01) | Our own small renderer, portrait tokens, the camera at 60 degrees: «изометрия заметно качественней», «берем жетон», «Да берем 60»; every place gets a model before v1 (`who-is-where-design.md`) | Painted figures: after v1 |

What they rest on, each page opened on 2026-12-28:

- **54:** "Always include a press state for a custom button" (Apple, [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)); the 0.97 is Emil Kowalski's ([advice](https://emilkowal.ski/ui/7-practical-animation-tips)).
- **55:** Baldur's Gate 3 lets a roll be skipped and still shows its total ([patch 8](https://steamdb.info/patchnotes/9069716)). Against a long one: "don't make people wait for an animation to complete before they can do anything" (Apple, [Motion](https://developer.apple.com/design/human-interface-guidelines/motion)). Nothing was found on how long a die should turn; Stas set the page to "fast", 0.4 s, and the phone has the last word.
- **56:** a second bar that "lags behind showing the player how much damage they received" ([Derek Daniels](https://derek-daniels.squarespace.com/blog/2013/3/1/damage-presentation), on fighting games), and animated transitions in place of changes that are easy to miss ([Nielsen Norman Group](https://www.nngroup.com/articles/change-blindness/)).
- **57:** Hearthstone lights its End Turn button when every possible action is taken ([wiki](https://hearthstone.wiki.gg/wiki/Gameplay)). Against it: decision 19's risk of a touch by mistake, and Vera (§16).
- **58:** the stamp in Papers, Please on phones, which its author would not give up ([Lucas Pope](https://dukope.com/devlogs/papers-please/mobile)). No study of a drawn strike or a signature was found: this one is taste, on a page seen once a hero.
- **59:** a haptic feels right "when it happens occasionally, but become tiresome when it plays frequently", and one pattern never serves good and bad news (Apple, [Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics)), which is why a wound is an impact and "success" is kept for the code and the signature. A haptic on every button "would be excessive" ([FanDuel's guide](https://fanduel.design/formation/guidelines/haptics)).
- **61:** a menu that opens out of its button shows "a very clear and direct relationship between the button and the content contained within", and glass should not fade: "Instead of fading, Liquid Glass objects materialize in and out" (Apple, [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/)); how shapes tear and join is in [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views). In Owlbear Rodeo a new die "bubbles underneath the roll button" ([Designing for Fun](https://blog.owlbear.rodeo/designing-for-fun/)). Against it: "Don't use Liquid Glass in the content layer" (Apple, [Materials](https://developer.apple.com/design/human-interface-guidelines/materials)); the tile floats over the story with the controls, takes a tap and is gone in two seconds. And "delight turns into distraction on the tenth, twentieth, or hundredth time" ([Nielsen Norman Group](https://www.nngroup.com/articles/liquid-glass/)); hence short, inside the die's own time, and with the slider. Not taken: glass that comes up in place; a dark tile, the heaviest thing on a light page; the die itself of glass, which the system cannot cut into faces; a die that falls in; a tile that goes back into the dock; a die that falls behind the dock as its glass melts. Clear glass was not offered: over our paper it turned grey on his phone (decision 20).

What the sound rests on (63 to 67), each page opened on 2026-12-28:

- **63, the things:** "The sound of things coming together or locking into place is satisfying and rewarding" ([Joseph Marchuk](https://www.audiokinetic.com/en/approaching-ui-audio-ui-design-perspective-2), a game sound designer: advice).
- **63, how little of the bass:** music that repeats each action "draws attention to itself. Don't do it." ([Soundfly](https://flypaper.soundfly.com/write/film-music-mickey-mouse-operation/), a film-music teacher: advice). Disco Elysium's music follows the place and the time of day, "more about setting the right mood than supporting or narrating the action" ([its composers](https://techradar.com/news/disco-elysium-how-cult-heroes-british-sea-power-wrote-its-bafta-nominated-score): example). Against anything under the text: background noise, speech and music have "a small but reliably detrimental effect on reading performance" ([a review of 65 studies](https://pmc.ncbi.nlm.nih.gov/articles/PMC6139986): study), which is why the pen is off until asked for.
- **64, the session and the silent switch:** on silent, people "also want to silence nonessential sounds, such as keyboard clicks, sound effects, game soundtracks", and `ambient` is for "a game that lets people play music from another app during gameplay" (Apple, [Playing audio](https://developer.apple.com/design/human-interface-guidelines/playing-audio): rule). Muting the soundtrack and keeping the effects while another app plays is Apple's own example ([`secondaryAudioShouldBeSilencedHint`](https://developer.apple.com/documentation/avfaudio/avaudiosession/secondaryaudioshouldbesilencedhint)). The same guide points short sounds to the system's sound services, which have no volume of their own.
- **66, the row:** "Tap a ringtone or alert tone to hear it and set it as the new sound" (Apple, [tones on iPhone](https://support.apple.com/118402): example), and "no more than about five segments on iPhone" with "content with a similar size in each segment" (Apple, [Segmented controls](https://developer.apple.com/design/human-interface-guidelines/segmented-controls): rule). Nina found no guideline, study or game on choosing among sounds, and no source for a sample on letting go of a slider; the latter is ours, after the live samples under the other two sliders.
- **Repetition:** "Create 8-12 variations by varying pitch, volume, timing, or mix" ([Not Boring](https://notbor.ing/words/the-sound-of-software): advice), and Apple's "randomize a sound file's pitch and volume during playback, instead of creating different files" (the same guide, on visionOS). We do both, with fewer files.
- **What was checked, and how.** Claude does not hear. The clips were measured, and a listening model was asked. With no names given, it told the picked three and the miss apart in four random orders of four, and day from night in every pair. The verdict by ear is Stas's.

## 16. Read by

**Vera** (the `vera` subagent, 2026-12-04) read only the words of the four screens, a person card and the "New ink" line, as text. The narration and the card line in her sample were mine, not a run. She understood the bar at once ("The tabs make sense to me: a drawing of who is standing where, a map, and a list of people") and the legend ("pencil is someone else's notes and ink is ours. I liked that the moment I read it"). Nothing was dull. What she would ask aloud, quoted:

> "Roll no. 11": number eleven of what? Is eleven good? It looks like a lottery ticket.
> "No serious wounds to be seen.": who is the man in the helmet, and whose wounds? [...] It sits under the question "What do you do?" as though it were the answer to it.
> "[What else]": what else what? Other choices? Other questions for Osric?
> "You can get here this turn": where is "here"? What is a turn? Am I supposed to tap somewhere?
> "Who's where", with a picture of a plot of land: fine once I opened it. Before that I thought it was a list of names.
> "[two short vertical bars]": I think it's pause. Pausing what, a story?
> "Snitt", "No longer alive": who was he? Did I lose an earlier part of the story?

Where she nearly became a passenger: "If the game has already asked for thirty on my behalf, then the three buttons are just decoration." That was my sample card line, not the design; a card's "Remembers" must only ever hold what the player saw happen.

What changed here because of her: the health sentence left the dock (§7.1), and pause carried its word, until Stas removed the pause the same day (§7.1). What did not change, because the words are decided and in the table already: "Roll no. 11" (0098; tapping it explains it), "What else" and "You can get here this turn" (`UI_WORDS`). Stas left the three as they are (decision 7).

**Vera on the screens before the table** (the `vera` subagent, 2026-12-04) read the words of sign-in, the table link and Settings; not the developer screen. She would not have got through alone, twice over:

> I don't have a ChatGPT plan. I pay for Claude Pro. Nothing on this screen tells me whether Claude works, so I would never get past "Sign in with ChatGPT."
> "Start the game on your Mac.": Start what? I haven't installed anything on the Mac. Is there a second program? Where do I get it, and will I have to use Terminal to install it?

Neither is this design's to fix. The first is the standing question of her plan against the full switch to ChatGPT (decision 0091), which waits on Stas. The second is variant 4a itself: the table runs on a Mac, and how a player who is not Stas gets it there is Friends and Family's work. The prompt is the app's existing line.

What changed because of her, and she has not read the changed lines:

> "How much is left": How much of what? Money, time, messages?
> "A tap when it is your turn": A tap meaning the phone vibrates? Or a sound?
> "Fine Print 0.4": Is 0.4 a version? Does that mean it isn't finished?
> "Last table: veras-air.local": That's my laptop's name with '.local' on the end. Why does a table have my computer's name? And why is there a 'last table' when this is my first time?

They became "How much of your plan is left", "Vibrate when it is your turn", a "Version" row, and the Mac's name without `.local` (a last table on a first visit was my sample's fault; the row shows only when there is one).

What did not change: "Fine Print" read to her as a link to terms ("I thought it was legal small print"); the name is decision 0092. Nothing was dull, and one phrase pleased her: "'Sit at the table' is the one phrase I liked. It sounds like an invitation and not like a button." With the code in place of the link, that phrase now stands only in the question "Sit at this table?" and on the developer screen.

**Vera on the fight turn** (the `vera` subagent, 2026-12-05) read the lines-with-a-mark dock as text, in English and in Russian, with a foe that yields; the story lines in her sample were mine, not a run. She did not stop and she chose for herself: "I didn't quite [become a passenger]. [...] On screen 3 I was choosing again, completely." What she would ask aloud is all the table's wording, none of it the layout:

> "Action" and "Bonus Action". Is that a kind of turn? Can I do both, or only one? "Bonus" sounds like a prize, like a free extra.
> "goblin 1". There's only one left, so why the number? It sounds like a label in a spreadsheet, not a creature.
> Two buttons both say "Healing potion". [...] To my ear it's a stutter, like a typesetting mistake.
> "What else" / «Что ещё можно». What else what?
> "End turn" with the hourglass. If I press it by mistake, do I lose my turn?
> "Accept the surrender of goblin 1" reads like an official form after "It yields. Your call."

None of these lines changes here: they are the table's, and they go to the tone guide with row 7's three. Her question about "End turn" is the risk named in row 19.

**Vera on the dock after the strike, the page turn and the rolls** (the `vera` subagent, 2026-12-05, three rounds, in Russian and in English; she read the dock's text with the story above it). The first wording failed and is not used: of "You have acted this turn. Before it ends you still have one Bonus Action and can move." she asked "a bonus for what?", and of the band word under the potion's target: «Самое непонятное место. Я прочла это как «зелье можно пить только вне боя», то есть сейчас нельзя.» The lines of §7.1 and §7.2 she read like this:

> The obvious small thing is to give Ilsa a healing potion, and I have two. That's what I'd tap. On the second screen I can see the other choices, and I can see what's off the table and why.

> "Your main move this turn is made. You still have time for something small.": I worked it out, but why is drinking a potion small and swinging a sword big? I'm accepting the rule without understanding it.

> "[a grey line with a small die] what was rolled": what am I supposed to do with that? Is it a dice roll I should be reading? I'd ignore it and hope nothing depends on it.

> The road scene ends on a single "Turn the page" button. That's fine; it's a book.

In Russian: «Ильза без сознания, а у меня два зелья, так что я нажму «Зелье лечения»», and of the page: «Это настоящее начало главы, и хочется перевернуть страницу.» What she still stumbled on, left as it is: the two "No time left for this on this turn." in a row read "like a form"; "Action Surge. Used up": "I never used it, so how is it already gone?" (the example was Claude's, not a game's); "Dodge" as a main move, "Go…", and the Fighter's moves by their names, which is what "What else" holds today.

**Vera on the Go pick** (the `vera` subagent, 2026-12-23) read both steps of "why first, then where" as text, in English and in Russian, with two story lines above that were mine, not a run. She chose for herself and did not become a passenger: "Someone is shooting at us from the mill door, so I would hide. I'd tap 'Behind something' and then 'the gatepost' or 'the water trough', because those say ✓ and the other two cost me something." What she asked:

> "Disengage: takes your action": "Disengage" is in English and has a capital letter. Is it a special move? The Russian, «Отойти без удара в спину», explains it plainly.
> "takes your action" / «за действие»: which action? [...] If I run to the woodpile, can I still do anything else?
> "Leave the yard — ... mill door": the goblins are standing by the mill door. Do I leave through them?
> «Встать рядом со своим — прикрыть его»: both my friends are women, and the masculine «своим... его» put me outside the scene for a moment.

And of the Russian: four "stand"s in a row («Встать рядом», «Встать рядом со своим», «Встать за чем-нибудь», «За чем встать?»).

What changed because of her: the cost says what is lost, "but no strike this turn" and "running: no strike this turn", not the rule's name; «К своим — прикрыть, подать зелье» with no gender; «За чем-нибудь» and «Где встать?», one "stand" left; a way out says who stands at it. The table above has the changed words; she has not read them. What did not change: "Go. What for?" ("After a second I understood"); the kennel, which she wanted to bark ("I pictured a dog and got only a box"), is the place record's prop and goes to Zoya with the mill's next scene change. Her reading of "Behind something" as shelter is noted under decision 37; Stas kept it as a place to go to.

She read the built words again on 2026-12-24, both languages, from the mill yard's first turn. "The goblin is already beside me, so why am I walking to it?" gave the two lines above; "the 'but' hangs on a trough" made the single place of "Step back safely" read "the water trough. No strike this turn". Kept against her: «шагом» ("that is how a horse goes"), the word on the boards Stas took. She smiled at "the gap in the hedge": "I know that hole; every dog I had found one."

**Vera on the waiting row** (fallback reader: a general-purpose subagent given the body of `vera.md`, so it may still have seen nat20-table's CLAUDE.md; 2026-12-24 and 2026-12-25, three rounds, in English and in Russian; she read the screen moment by moment as text, with story lines that were mine, not a run). She always knew whose turn it was: "The waits were short, and I knew whose turn it was." What made her smile: "the little feather pen bobbing and drawing a line under itself", and "the three dots under Torva's face. It looks like she's writing me a message, and that's a nice way to wait." What changed after her:

> "Listening", next to my own face. Am I listening? I'm waiting. In Russian, "Ты слушаешь" sounds like someone checking up on me, the way you say it to a child who has drifted off.
> "Maren is still thinking". The word "still" made me wonder whether something was wrong. Is she stuck?
> "is thinking it over": after six seconds the words change and the dots slow down. Is Maren hesitating, or is my phone stuck?
> Moment 1, "the bar at the bottom shows only your own face, no words": is that me waiting? Can I type now or not? A face with nothing beside it looks like something didn't load.
> Torva's greyed face on the bad evening. That greying belongs to the story, and the explanation belongs to the computer, so the story and the computer got mixed up in one picture.
> Torva is a woman with an axe in a village; she can't have a subscription. My bill coming out of her mouth knocked me out of the story harder than the stop itself.
> «лимит твоего плана». In Russian nobody says "план" about a subscription; we say "тариф".

Still open after her third round, both about the stop: "If I press it, is my evening kept? Will Torva and Maren be where I left them when I come back?" and, of the line itself, "Until then Torva was a person who 'is thinking'. In this sentence I learn that Torva was never thinking, ChatGPT was." Nothing resumes a stopped game today, so the line promises nothing; a resume is its own question for Stas. The words of her last round were settled after it ("there is no word on when you can play again" replaced "ChatGPT did not say when it comes back", whose Russian «он» she could not place) and were not read again.

**Vera on the health line and the table's row** (the `vera` subagent, 2026-12-25, a fourth round, once in English and once in Russian; the screen as text, story lines mine, not a run). In both languages she took the heart and the number for the hero's health without help, where the bare bar under the portrait had been "Is it health? Time? Is it loading?" in an earlier round. She did not stop, and she wrote her own question on her turn. What she asked, and what was done with it:

> "17 of 20", "5 of 20": I took it for health, because of the heart. Nobody says so.
> The small arrow pointing right, beside the number: does it open something, or is it "next"? I would be afraid to press it.
> The rings around the faces: I thought it meant they are thinking. But in Moment 1 all three have the ring, and only "Torva is thinking" is written. Then Maren and Ilsa go pale and have said nothing. Did they decide to keep quiet, or did I miss something?
> «Решила, что кольцо значит "сейчас занят", а бледный значит "уже всё". Но Марен и Ильза так ничего и не сказали. Они промолчали, или я пропустила?»

Kept: the arrow, because the line opens the sheet and Apple marks a line that opens something the same way; nothing is lost by a tap. Open: the ring that ends in silence. She read it right both times (they kept quiet) and both times wondered whether she had missed a line. It is what showing several at once costs, and it is looked at again after the first game with it. Her other questions were about the fight turn's lines, which do not change here: "goblin 1 / walk" ("it reads as if the goblin is out for a stroll"), and a potion with Maren's face when she wanted to drink it herself.

**Vera on the reader's pace** (the `vera` subagent, 2026-12-25) read the words of the page that waits and of the stop before a fight twice, in English and in Russian. Her first reading changed two things. "3 more", the count of unread lines: "beside three faces, I thought three more people"; it is "Read on" now, with no number. "Into the fight", tapped: "I expected to do something. Instead I was shot at twice and everyone else moved first"; so the stop says who goes first. On the second:

> "Read on": the text moves up and I see the rest of the wolf sentence. I would tap it without thinking [...] I expect only more text, nothing decided for me.
> «Читать дальше»: Ничего в игре я этим не решаю, просто листаю.
> "Into the fight": it says "Goblin 2 goes first", so perhaps I only watch him. I am not sure whether I am agreeing to fight or just turning the page.
> «В бой»: Скорее нет, просто „поехали“. Выбора всё равно нет, кнопка одна.
> "Your turn": the arrow points up, so the panel with the sword buttons slides up [...] For a second I would wonder if it means "finish reading, then tap" or "you are already late".

Kept: "Into the fight" for a tap that decides nothing, since the fight has begun by the rules and one button offers no choice. Open: "Your turn" as a hurry; looked at again after the first game with it.

**Zoya on the chapter page's drawings** (the `zoya` subagent, 2026-12-05) chose what the Dead Man drew, against the places' records, the map's notes and her own earlier pages on his drawings. Her rule: "A place shows the Dead Man's drawing at the map place it sits `in`, with any company ink drawn onto that drawing. A separate company drawing stays on the map only." Her picks stand in §7.2 except where rows 24 to 26 and 28 overrule her. On the mill: "He knew the lane and the dogs, never the inside. A smuggler's drawing of Pell's cellar would plant a fact nobody wrote." On Saltmouth: "Boat: cut. On a dead smuggler's map a boat reads as *his* boat, and no card answers that." and, of the gull, "Of the whole town (walls, charter, warden) he drew the one thing there that pays no duty. The page never says so." On Wendford after the stocks: "On a page shown at every return, the hat mocks Col more than it mocks the institution, and the deed already shows on the map." She proposed no captions, so the page adds no player-facing words and Vera was not asked. Her page and the drawings are in the project's files (`assets/generations/chapter-ornaments-v1/`), not in a repository.

**Zoya** was not asked about the rest: no pack, scene, card or told line changes here.

**Lev** (the `lev` subagent, 2026-12-04) read the first draft against nat20-table main 8643f77 and found no case at the table where B is wrong against A; Stas chose A after it, and Lev has not read this revision. His findings on the first draft, all folded in:

- Must: the card closed the field "until voted", which rebuilds the corridor decision 0083 removed (`page/chrome.ts:79`, "Or say your own"). Fixed in §7.1.
- Must: "New ink on the map." with «Показать» and the dot from game start had no carrier in the wire. Added: the `note` beat, the dot's two causes.
- Should: no field for refusal lines, a card's votes and decided mark, roll faces, or the row the scroll stops at; no surrender, level-up or road prompt. Added in §5 and §7.1.
- Should: the goldens held no come-back moment. Added in §12.
- Should: B's costs were understated (rules in `page/app.ts`, what the page does at once on a tap, the hash). Under A the same list is what gets ported (§4).
- Should: People in the swipe gave the map a second edge; no dock on Map hid an open card. Changed in §7.1.
- Should: reversals of accepted designs were unlisted, PR 8 contradicted 0093's "revisit when", and 4b was reopened in passing. §2, §6 and §15.2 changed; PR 8 cut.
- Cut at his word: tap-to-move, `attach.have`, PR 8.
- Kept against his word: §3, because Stas asked where the earlier designs were.

**Vera on the suggested lines and the portrait** (the `vera` subagent, 2026-12-26; the screen as text in English, story and lines mine, not a run). She did not stop. The three lines were "Help, but only because of 'Or say your own'. The 'or' did it. For the first moment, before my eye got down to the grey words, they looked like a menu of three. When the line landed in the field as text I could touch, they felt more like suggestions." What she stumbled on, and what was done with it:

- She expected a tapped line to be sent at once: "For a second I would wait for Bertil to speak. Then I see the orange arrow, know it from messages on my phone, and understand that it is not sent yet." Kept: the second is the price of being able to change the words.
- Close to a passenger at the first tap: "I chose 'Ask Bertil when he last saw the girl' not because I had a thought about the girl, but because I did not know who anyone was and the line knew more than I did." The girl was in my line and not in the story I gave her, so a suggestion may name only what the story has told this player; it joins the prompt's rules and the build's checks.
- The portrait: "I think it opens something about Bren [...] I would not tap it in the middle of a sentence, for fear of losing what I wrote." It is there only while nothing is written. She read it in the arrow's corner; it stands beside the field since (decision 50).
- With the keyboard up the lines are gone: "if I had wanted to reread one of them, I would wonder how to get them back." Kept: they come back when the keyboard goes, as the table's moves do (decision 18).
- "What else" read as half a sentence again ("I read the two as one broken sentence"), as on 2026-12-04. The word is the table's and waits for Stas.

**Vera on the filled "End turn" and the switch** (the `vera` subagent, 2026-12-28, five times; the screen as text in both languages, not a run). The first time the told line was the long one and the switch "Vibration"; both changed after it.

- The long line beside the orange button: "The sentence offers me a choice, the colour has made it already. I would press it and not feel I had decided anything." With the first sentence alone she took the button as "the game pointing with its finger", and stopped "for a second" over "What else": "'main move' makes me think there is also a smaller move, and that I may be giving something up." Both times: "By the third fight I would press orange without looking." Kept, with its price named in §8.1.
- "Vibration", in the group "Reading": "Does it buzz with the letters as they appear?" As "Vibrate at big moments": "the telephone buzzes in my hand when something important happens in the story. A heavy blow, somebody falls, perhaps a lucky throw of the dice."
- The rows of "In the game", read a third time as "At the table": "which table? I am on a sofa with a phone", so the group is "In the game". The die: "I assume it changes only the waiting, not my luck." The last row was "when your main move is made", which she took for the blow and read twice; it is "in a fight" now, and reading that wording last she took it right ("it glows when I have done all I can"), though the Russian line "stumbles in my ear". She would leave the light on, turn the vibration off, and move the die's slider once "to see the die turn".
- "Animation speed", with a die under it: "Only the die, or everything that moves? I took it as the die for certain, the rest of the fight probably", and not the narrator's words, "because they have their own slider". "At once": "just the number lying there"; «сразу» made her pause, since it "could also mean 'starts right away'". Kept: "Text speed" ends in the same word, and the die shows it. "Fast" from the start, read last: "does not trouble me. I came to read, not to watch a cube."
- "What else", in English: "What else what? What else can I do, or what else happened?", as on 2026-12-04 and 2026-12-26. The Russian one answers it. The word is the table's and still waits for Stas.
- «Главное дело этого хода сделано»: "the same root twice, close together". The table's line, not changed here.

**Vera on the group "Sound"** (the `vera` subagent, 2026-12-28, three times; the screen as text in both languages). She never became a passenger: "With the three rows of buttons I would be choosing by ear, not by the words." What changed between the reads:

- "Things" («Вещи»): "In a game I first thought of belongings, what I carry in my bag. In Russian it is worse: «Вещи» is clothes and luggage." Then "Sounds", under the heading "Sound": "Is that the same thing twice?" It is "Effects" now, which she took right in both languages; the Russian word made her think of flashes first, and "the heading «Звук» put me right".
- "A success" («Удача»): "Is this luck or success?" So "It worked" («Получилось»). "A healing" («Лечение»): "a course of treatment, a clinic, drops three times a day". So "You feel better" («Полегчало»): "that is what one says aloud after a pill or a small glass".
- "Potion" beside "Vials": "Isn't the potion in the vial?" So "Gulp" («Глоток»): "I heard it before I touched it". «Кости»: "Bones or dice?" So «Кубики».
- "The pen scratches as it writes": "Which pen? Who is writing?" So it is the Narrator's.
- Kept against her: "Inkwell" («Чернильница»), "What does an inkwell sound like?", since a tap answers it; «Кружки», which she can read as circles, since «Монета» beside it puts it right; "Steel", which she takes for a sword.
- **Open:** "Why is a pen music?" The pen by the volume of "Music" is decision 67. She guessed what it does, and would rather have had the pen without the music: "the pen alone is exactly what I would want".
- After her last read three lines were reworded and not read again: "The Narrator's pen" (was "Hear the Narrator's pen", since «Слышно … (выкл.)» says a thing and denies it), "Its volume follows "Music".", and the new "Tap a sound to hear it.", because "nothing on the screen says that touching a button plays it".

## 17. Sources

nat20-table: `docs/design/registries-and-picture-book-design.md`, `docs/design/party-map-design.md`, decisions 0093, 0098, 0101, 0105, 0106, 0107, 0080; `game/src/page/reduce.ts`, `chrome.ts`; `game/src/seat-wire/messages.ts`; `tasks/registries/`, `tasks/sign-in-with-chatgpt/`. nat20-app: `docs/system-design.md`, `docs/brief.md`, `docs/quality-gates.md`. Design system «Fine Print» v19: https://claude.ai/artifact/4JAabAo9XsvNAPPzVgKMsB. Earlier designs: Glass Table iPhone https://claude.ai/artifact/DXFXHd5L8fhemaAFan1zSF, Picture Book Table https://claude.ai/artifact/8mAsZEZfHCFXtt4eUQPebd, the October SwiftUI design system https://claude.ai/artifact/78zLwdKabKmkyN7gSkioR9.
