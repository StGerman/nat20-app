# The dock's field: where its state lives

- **Status:** Proposed, 2026-12-26. For Stas's review; no code until he accepts it. §6 added the same day at his asking.
- **Asked by:** Stas, 2026-12-26: «эта форма становится достаточно сложной в поведении. Есть рекомендации по рефакторингу? [...] машину состояний или какой-то специальный пакет для форм? [...] как это связано с остальными формами: например, нужно ли нам переиспользовать общий клиентский код?»
- **Builds on:** `picture-book-system-design.md` §4.3 (view state), `picture-book-design.md` §7.1 with decisions 48 to 51 (app #120 and #122, both still open). What the player sees is decided there; this file moves no pixel but one (§5).
- **Checked on:** app `master` 334db80.

## 1. Answer

1. **A state machine, yes; a package, no.** We already write them by hand: `Pen` and `Reading` are plain value types with a few named states, kept in `TableViewState` and tested with no screen, and `DockFace` is one enum made by one function. The field is the part of the dock that never got one.
2. **Two small types.** `Draft`: what the player is about to say, and where it came from. `DockParts`: what stands in the open dock, computed from the screen, the draft and the focus.
3. **Shared code: one field, used twice.** The app has two places where a player writes, the dock and the arrivals book. They share the draft and the field's view, and nothing more.
4. **The suggestions are logged from the first day** (§6): what was offered and what was sent, one line a question, in the run folder.

## 2. What is wrong today

| What | Where it lives |
|---|---|
| The words typed | `TableViewState.typed`, a bare `String` |
| Whether the field is focused | `@FocusState` in `DockView`, and another in `BookPage` |
| Whether the keyboard is up | `TableViewState.keyboardUp`, set by `TableFrame` |
| What folds while typing, whether the field is open, its placeholder | private properties of `DockView` |
| Trimming, emptying and sending | written twice, in `DockView.sendTyped` and in `BookPage` |
| Putting words back when nothing can be sent | `TableStore.answer` |

What follows from it:

- **No package test covers the typed words.** The rules sit in views, so only a simulator test can reach them.
- **Two fields drift apart.** #121 puts the arrow inside the dock's field; the book keeps its own older copy with the arrow outside, though its dock was meant to be "the same component as a scene's" (Stas, 2026-12-18).
- **A string cannot say where the words came from.** The seat wire asks for it: `text` carries `suggestion {n, edited}`. The three suggested lines (decision 49) need it too, to know whether another tap may replace what stands in the field.
- **Words can be lost.** With no connection they return to the field. When the table itself answers `refused`, the question opens again and the field is empty.

## 3. Options

| | For | Against |
|---|---|---|
| **A. Go on as now**, one more `if` in the view for each decision | Nothing to move | Decisions 48 to 53 add an arrow and a portrait, a source of words, a wait and a health rule to the same view; each is tested on the simulator only |
| **B. Our own value types**, as `Pen` and `Reading` are (recommended) | The pattern is in the code; tests run in milliseconds; no dependency | We keep the transitions honest ourselves |
| **C. The Composable Architecture** | A known pattern with test tools | An architecture for the whole app, not for one field. `Screen` is already a pure reducer, so the app would have two. The last version seen is 1.26.2, and its notes prepare a 2.0 with deprecations ([releases](https://github.com/pointfreeco/swift-composable-architecture/releases)) |
| **D. A statechart package** (SwiftXState) | Nested states, a live inspector | Announced in June 2026, 1.0.0 the same month ([forum](https://forums.swift.org/t/announcing-swiftxstate-actor-based-state-management-orchestration-library/87250)); a runtime for three states |
| **E. A form package** ([FormView](https://github.com/MobileUpLLC/FormView), [FormStateKit](https://swiftpackageregistry.com/futuredapp/FormStateKit)) | Validation, moving between fields | We have one field and nothing to validate: the player is never told they typed it wrong |

`TableKit` has no outside dependency today; C, D and E would each be the first. Apple's advice is the same split as B: a data model apart from the views "promotes modularity, improves testability, and helps make it easier to reason about how the app works" ([Managing model data in your app](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app)).

## 4. The two types

### 4.1 `Draft`

A value type in `TableUI`, held by `TableViewState` in place of `typed`.

```swift
struct Draft: Equatable {
    enum Words: Equatable {
        case none
        /// One of the table's suggested lines, untouched.
        case suggested(n: Int, text: String)
        /// The player's own; `from` is the line they changed, if any.
        case own(String, from: Int?)
    }
    private(set) var words = Words.none
    /// Sent, and not yet taken by the table.
    private(set) var sent: Words?
    /// The suggested lines tapped at this question, in order (§6).
    private(set) var tapped: [Int] = []
}
```

| Event | `none` | `suggested` | `own` |
|---|---|---|---|
| The player types | `own` | `own`, from that line | `own` |
| The field is emptied | – | `none` | `none` |
| A suggested line is tapped | `suggested` | the new line replaces it | nothing: own words are never overwritten |
| The arrow | nothing | sends with `edited: false`; `none`, kept in `sent` | sends, with `edited: true` if it came from a line; `none`, kept in `sent` |
| Not sent, or `refused` by the table | `sent` comes back | stays, `sent` is dropped | stays, `sent` is dropped |
| The next question opens | `sent` is dropped | becomes `own`, from no line | the words stay, `from` is cleared |

- Blank text counts as empty, in one place.
- Words left in the field, untouched or changed, are the player's own at the next question: a line's number means nothing there, and `suggestion {n}` sent with it would name another question's line in the log (§6). `tapped` starts empty again for the same reason.
- What stands at the field's right is not stored. It is the arrow, inside the field, when there are words, and the hero's portrait, beside it, when there are none, so the two can never both be there to tap. The motion between them (decision 52) hangs on that one value and on nothing else, so a second letter moves nothing.
- The suggested lines stay in `Screen`, where the reducer already puts them and clears them at each question. The draft copies only the one that was tapped.

### 4.2 `DockParts`

What stands in the dock while it is whole, from one pure function of the screen, the draft, the focus and the health rule (decision 51).

```swift
struct DockParts: Equatable {
    var health: Bool
    var lines: Lines        // none, waiting, suggested, fight, card, reaction, pick
    var field: Field?       // alone or under lines, with its placeholder; nil when the list alone answers
    var side: Side          // hero (beside the field) or send (inside it)
}
```

`DockView` draws the parts and decides nothing. `DockFace` stays as it is, one level up: it says whether the dock is whole at all.

### 4.3 A fight and a quiet scene

It is one dock already: `DockView`, `DockLines` and the field are the same in both. What differs is what stands above the field and what a tap on it does.

| | Quiet scene | Fight turn |
|---|---|---|
| Lines | three suggested ones (decision 49) | the engine's moves, each with a mark, its cost and its target |
| A tap on a line | fills the field; the arrow sends | acts at once, or asks whom or where first |
| Under the lines | "What else", when the table offers a move | "What else" and "End turn" |
| After the main move | – | one told line, and only what is still worth offering |
| Health line | while the hero is hurt | always |
| Field, draft, arrow and portrait, folding while typing | the same | the same |

- **The two taps differ on purpose.** A fight's move is a rule with a price the engine knows. A suggested line is a sentence in the player's mouth, so they get to change it. The two never stand in one dock: out of a fight the table's own moves are in "What else".
- **One place asks "is this a fight?".** Today `DockLines` asks whether there is a `budget`, `Chrome` whether the form is `moves` and the prompt `combatTurn`, and the health rule would ask `chrome.fight`. They are not the same question: on another's turn in a fight there is no budget. `DockParts` asks once and hands the views `lines: .fight`.

### 4.4 What stays in the views

`@FocusState` can live only in a view, so the view keeps it and passes its value in. `keyboardUp` stays too: it moves the bar and the story, and with a hardware keyboard it differs from focus.

## 5. The other forms

| Where | What is written | Shares |
|---|---|---|
| The dock, iPhone and Mac | The player's words | `Draft`, `WordsField` |
| The arrivals book | The player's words to the clerk | `Draft`, `WordsField`. The arrow moves inside the field: the one pixel this design moves |
| Bag, "Give", the search line, picks, cards | Nothing: buttons send at once | Only `TableActions`, as today |
| Settings, developer: a table's link | One link, by a developer | Nothing |
| The Mac's menu bar | Nothing | Nothing |

- **`WordsField`** is the `DockField` of #121 under a name both can use: the text, the arrow with its motion, who stands beside the field when it is empty, and whether the glass is the field. The book has no hero to show yet, so nobody stands there and the arrow grows where the field already ends.
- **No general form layer.** With two uses that differ in what stands above the field, a shared "form" would be a guess about a third.
- **In the book a tapped answer still sends at once.** It answers the clerk's question; a suggested move in a scene is a draft of the player's own words.

## 6. Learning from the suggestions

Stas, 2026-12-26: «надо логировать что именно было предложено игроку и что он отправил на самом деле, нам нужен feedback loop на подсказки». The log is the table's, in the run folder; the phone only says what the table cannot know.

### 6.1 What is there today, and what is missing

| Known already | Where | Missing |
|---|---|---|
| The rows sent to the phone | `seat-wire.jsonl`, every message to the seat | which model and prompt wrote them, how long it took, why there were none |
| What the player answered, with `suggestion {n, edited}` | `inputs.jsonl`, as the seat's own line | the question it answered, and the time |
| – | – | whether the lines were ever on the screen, and which ones the player tapped and then left |

So the two halves are written, but nothing joins them. The terminal table only counted (AGT-49: shown, as offered, edited, own), and a count cannot say why a line was bad.

### 6.2 The record

`suggestions.jsonl` in the run folder: one line for every question the suggester was asked at, written when that question closes.

```json
{"at": "2026-12-27T18:04:11Z", "ask": "a14", "scene": "s1", "hero": "bren", "lang": "ru",
 "model": "…", "effort": "low", "prompt": "<sha256 of prompts/suggest.md>",
 "rows": ["…", "…", "…"], "none": null, "rows_ms": 3100,
 "seen": true, "tapped": [2, 1],
 "sent": {"kind": "text", "text": "…", "n": 1, "edited": true}, "answer_ms": 21400}
```

- **`none`** says why there were no rows: `timeout`, `error`, `unusable` (not three lines, or too long) or `late` (the player had answered).
- **`seen` and `tapped` come from the phone**, on the answer it sends anyway: an optional `suggestions {seen, tapped}` on the seat wire's `intent`. `seen` is true once the lines, and not only the bars that wait for them, stood in the open dock. Without it, a player who never saw the lines would count as one who turned them down. `Draft` keeps `tapped`.
- **`sent`** holds whatever closed the question: words, or an option or a command with no text.
- **The suggester's input** goes to `inputs.jsonl` like every agent's, under its own seat name and the same `ask`. The leak scan then covers it (Rule 3), and a question can be asked again later with another prompt.
- **A log that cannot be written never stops the game**, as with the seat's tape.

### 6.3 The loop

1. **Play.** The log is written at every table with suggestions on.
2. **Read.** `nat20-dev suggestions <run>...` prints the counts and then every question with its three rows beside what the player sent. The run's analysis starts from the rows nobody took and the ones that were changed.
3. **Change** `prompts/suggest.md` in a PR that quotes the questions it answers.
4. **Replay** the saved inputs of past questions through the old prompt and the new, and put both answers beside what the player really sent. This is before the merge, and it needs no new game.
5. **Play again.** `prompt` in the record tells the versions apart.

### 6.4 What to read from it

| Measure | Reads as |
|---|---|
| Of the questions where the lines were seen: sent as offered, changed, own words | how the lines are used |
| Tapped, then replaced or left | nearly right |
| Which place was taken: something to do, to say, another way | whether three kinds are worth having |
| `rows_ms` against `answer_ms` | whether the lines come before the player has already begun |
| `none`, by reason | faults |

- **"Taken" is not the goal, and no prompt is chosen by it.** The easiest way to raise it is to write what anyone would press, and that makes a passenger; Vera was close to one at her first tap (`picture-book-design.md` §16). The guard is the share of answers in the player's own words, against games without suggestions. If it falls, the lines are too much, whatever else improves.
- **The numbers are small.** A person sends about 32 to 35 lines in a game of the Mill, and there is one regular player. Until there are more, the pairs are read one by one and the counts only point at where to look.

### 6.5 Who sees it

- It holds the player's words, as `inputs.jsonl` does today, and goes where the run folder goes: the private runs repository, and nowhere new. Once other people play, the privacy page has to name it.
- **No agent reads it.** That a line was suggested never reaches the Narrator or the companions: the AI players are not told who at the table is human (nat20-table decision 0156).

### 6.6 Other ways

| | Why not |
|---|---|
| Count only, as AGT-49 did | Says how many, never which or why |
| Join the two existing files afterwards | They share no question id and no time |
| Langfuse alone | Off without its keys, and it never sees what the player answered. The suggester's call is traced there like any other |
| The phone sends its own analytics | A second channel out of the player's device, for two fields |

## 7. How we know

| What | Lowest layer |
|---|---|
| Every cell of §4.1's table | test, no model (`TableUITests`) |
| The parts for each prompt, typing and not, whole and hurt, in a fight and out | test, no model |
| Words come back after `refused` and with no connection | test, no model |
| The keyboard stays up from the first letter to the second, when the arrow comes and the portrait leaves | UI test on the simulator (#121 has it) |
| Each way a question can close gives one right line in `suggestions.jsonl`; no suggestion mark reaches an agent's input | test, no model (nat20-table) |
| The phone's `seen` and `tapped`, for lines held back, shown, tapped twice, never tapped | test, no model |
| One Mill scene with suggestions on: a line for every question, and it reads true against the tape | a live run smaller than the exit run |
| The book's field after the change | UI test on the simulator, and a picture |

## 8. PRs, after acceptance

1. `Draft` and `WordsField`, used by the dock and the book; words come back after `refused`. After #121.
2. `DockParts`, with the hero's portrait, its motion and the health rule (decisions 50 to 52).
3. nat20-table (AGT-181): the suggester, `prompts/suggest.md`, `suggestions.jsonl` with `intent.suggestions` on the seat wire (contract first, a fixture, the app's hash moves with it), and `nat20-dev suggestions`.
4. The three suggested lines in the dock and the bars that hold their places (decisions 49 and 53), with `seen` and `tapped`.

The log lands with the first suggestion a player sees, not after it.

## 9. Revisit when

- a third place appears where the player writes;
- the draft must outlive the app being killed;
- a field gets rules the player can break;
- several people play often enough for §6.4's counts to carry a decision by themselves.
