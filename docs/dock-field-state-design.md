# The dock's field: where its state lives

- **Status:** Proposed, 2026-12-26. For Stas's review; no code until he accepts it.
- **Asked by:** Stas, 2026-12-26: «эта форма становится достаточно сложной в поведении. Есть рекомендации по рефакторингу? [...] машину состояний или какой-то специальный пакет для форм? [...] как это связано с остальными формами: например, нужно ли нам переиспользовать общий клиентский код?»
- **Builds on:** `picture-book-system-design.md` §4.3 (view state), `picture-book-design.md` §7.1 with decisions 48 to 51 (app #120 and #122, both still open). What the player sees is decided there; this file moves no pixel but one (§5).
- **Checked on:** app `master` 334db80.

## 1. Answer

1. **A state machine, yes; a package, no.** We already write them by hand: `Pen` and `Reading` are plain value types with a few named states, kept in `TableViewState` and tested with no screen, and `DockFace` is one enum made by one function. The field is the part of the dock that never got one.
2. **Two small types.** `Draft`: what the player is about to say, and where it came from. `DockParts`: what stands in the open dock, computed from the screen, the draft and the focus.
3. **Shared code: one field, used twice.** The app has two places where a player writes, the dock and the arrivals book. They share the draft and the field's view, and nothing more.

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
| **A. Go on as now**, one more `if` in the view for each decision | Nothing to move | Decisions 48 to 51 add a corner, a source of words and a health rule to the same view; each is tested on the simulator only |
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
}
```

| Event | `none` | `suggested` | `own` |
|---|---|---|---|
| The player types | `own` | `own`, from that line | `own` |
| The field is emptied | – | `none` | `none` |
| A suggested line is tapped | `suggested` | the new line replaces it | nothing: own words are never overwritten |
| The arrow | nothing | sends with `edited: false`; `none`, kept in `sent` | sends, with `edited: true` if it came from a line; `none`, kept in `sent` |
| Not sent, or `refused` by the table | `sent` comes back | stays, `sent` is dropped | stays, `sent` is dropped |
| The next question opens | `sent` is dropped | becomes `own`, from no line | stays |

- Blank text counts as empty, in one place.
- A suggested line left in the field becomes the player's own at the next question, because its number means nothing there.
- The corner is not stored. It is the arrow when there are words and the hero's portrait when there are none, so both can never show.
- The suggested lines stay in `Screen`, where the reducer already puts them and clears them at each question. The draft copies only the one that was tapped.

### 4.2 `DockParts`

What stands in the dock while it is whole, from one pure function of the screen, the draft, the focus and the health rule (decision 51).

```swift
struct DockParts: Equatable {
    var health: Bool
    var lines: Lines        // none, suggested, fight, card, reaction, pick
    var field: Field?       // alone or under lines, with its placeholder; nil when the list alone answers
    var corner: Corner      // hero or send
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
| Field, draft, corner, folding while typing | the same | the same |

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

- **`WordsField`** is the `DockField` of #121 under a name both can use: the text, the arrow, what the corner holds when it is empty, and whether the glass is the field. The book has no hero to show yet, so its corner is empty.
- **No general form layer.** With two uses that differ in what stands above the field, a shared "form" would be a guess about a third.
- **In the book a tapped answer still sends at once.** It answers the clerk's question; a suggested move in a scene is a draft of the player's own words.

## 6. How we know

| What | Lowest layer |
|---|---|
| Every cell of §4.1's table | test, no model (`TableUITests`) |
| The parts for each prompt, typing and not, whole and hurt, in a fight and out | test, no model |
| Words come back after `refused` and with no connection | test, no model |
| The keyboard stays up from the first letter to the second, when the corner changes | UI test on the simulator (#121 has it) |
| The book's field after the change | UI test on the simulator, and a picture |

## 7. PRs, after acceptance

1. `Draft` and `WordsField`, used by the dock and the book; words come back after `refused`. After #121.
2. `DockParts`, with the hero's portrait and the health rule (decisions 50 and 51).
3. The three suggested lines in the dock (decision 49), once nat20-table sends them (AGT-181).

## 8. Revisit when

- a third place appears where the player writes;
- the draft must outlive the app being killed;
- a field gets rules the player can break.
