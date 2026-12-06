# What heroes and foes carry: requirements and screens

- **Status:** Proposed, 2026-12-05. For Stas's review; no task rows until he picks a variant.
- **Asked by:** Stas, 2026-12-05: «А что там по инвентарю героев и противников, давай напишем требования и UI design и включим как часть истории с неймингом гоблинов волков».
- **Drawn on:** the canvas, page "Carry": https://claude.ai/artifact/QdTgMytUhzNxjBbZvYmtXw#page-carry (sheet today, A in Russian and English, three wolves by their number in words, B's parked foe card).
- **Builds on:** table #612 (a foe alone of its kind loses its number), table #620 (English names creatures, never handles), table decision 0114 (Proposed: the Narrator dresses nameless foes from the scene's text, `dress`), this repo's `picture-book-design.md` and `picture-book-spec.md` (the sheet opens from the hero's portrait; People shows a face only once met).

## 1. What is on the screen today

Checked on table `main` bdfc64d and app `master` cd84133.

| Who | What the player sees of their things | Where |
|---|---|---|
| The hero | One line: «Снаряжение: кольчуга (в руках или на себе), длинный меч (в руках или на себе), щит (в руках или на себе), зелье лечения» and «Кошелёк: 54 зм.». The line comes from the table's `/sheet` text (`seat-views.ts` `sheetRu`); the app splits it on " · " only, so it shows as one long run. The rest of that sheet says «вы» («Вы без сознания», «обучены», «Удерживаете»), against decision 36 («ты» everywhere). | «Лист», from the portrait |
| The hero, in a fight | A potion as a move, with "2 left" under it, only when someone is hurt (decision 33). | The dock |
| Companions | Nothing. Their People card has `look` (missing for the Mill's party) and "Remembers". | People |
| Foes | A name and a health band. No card. Not on People. | Who's where, dock targets |

What the engine has (no change needed to know it):

- Every creature's equipment is on its sheet (`ItemLine {id, name, quantity, equipped}`). A Goblin Warrior's is the SRD 5.2.1 Gear line: leather armour, scimitar, shield, shortbow. A wolf's is `wolf_bite`: a natural weapon stored as an item.
- `get_state` for a player (`CreatureObserved`) carries name, side, position, health band and visible conditions. No equipment. A sheet goes only to its owner and the DM (protocol §5).
- What a scene creature `carries` (coin, goods) is the DM's alone until `loot` (protocol §4.10, decision 0035).
- Core equips every slot at once: a goblin holds its scimitar, its shield and its bow together. "In hand" is not modelled; only the last action's weapon is known.

### 1.1 The rules already in force

Nothing here replaces these; the design only fills the gaps between them (Stas, 2026-12-05: «Там же целый свод правил был по именованию по местам и инвентарю, мы его потеряли?»).

| Rule | Where it lives (table `main` bdfc64d) | What it says |
|---|---|---|
| Name as the characters know it | `game/prompts/dm.md`, narration part | "Name creatures the way the characters know them: by the mark the scene gives them, or the name an NPC gave." |
| A foe's mark, and when to say it | `dm.md` `# fights`, table #597 (merged 2026-12-05) | A foe with no name of its own is told apart by a mark: what it wears or carries, or for a beast a mark of its body, as the scene's text gives it, never a thing added. Mark or place only when it first shows, after it moves, or when two of a kind could be confused; otherwise "he", "that one", "the other". A place is never a foe's name. |
| One thing, one name | `dm.md`, voice part | Once named, it keeps that word, is "it", or goes unsaid; never a synonym for variety. |
| Nothing added to a creature | Stas, 2026-12-04; #597 | No things, clothes or marks on creatures in content without his yes. |
| The Narrator dresses foes from the scene's text | decision 0114 and `docs/design/foe-clothing-design.md` (merged as Proposed, not built) | `dress` puts one worn piece on a nameless foe; the piece becomes its name at the seat; each fight wake gives the Narrator every foe's kit. |
| The seat's names | table #612, #620 | A lone foe of its kind has no number; English names creatures, never handles. |
| People | `registries-and-picture-book-design.md` (decision 0101), MAP-38 (`npcs.json` `names`), decision 0116 (titles on the person), Stas's naming rule (short names a non-native speaker can say, a different first letter each, one worn anachronism of clothing) | A person's forms are the only words the story underlines; a face only once met. |

The gap this design closes is where they don't meet. The prose rule (#597) can tell a foe apart only by what the scene's text gives, and the Mill yard's text gives its goblins one shared mark (green teeth) and its wolves none, while 0114, which would give each goblin a piece, is not built. So in the yard today the Narrator has the place once and "the other", and the seat has «гоблин 3» and «волк 2»: two names for one creature, which "one thing, one name" forbids.

## 2. The finding that ties naming to carrying

Two goblins of one stat block carry the same things. "The one with the bow" names all four Goblin Warriors at the Mill. So the gear the engine already has can never tell two of a kind apart. Only something that differs per creature can: a worn piece (0114), a wound, a place. Place was tried and rejected (the Narrator froze it into a name, 30 times in 37 lines). The wound changes during the fight, so a name built on it changes under the player's thumb.

So the two stories split cleanly:

- **The name** answers "which one?". Rule, from #612 and 0114 together: a person by their name; a creature alone of its kind by its kind («гоблин»); two of a kind by their worn piece once dressed («гоблин в олимпийке»); otherwise kind and number: «гоблин 3» today, «третий гоблин» if question 2(a) is taken. Today's «волк 1» on the phone is this rule working: two wolves stood, and nothing dresses a wolf.
- **What it carries** answers "what is it, and what can it do to me?". It is the same for every goblin and is never the name.

What stays open for beasts is question 2 in §6. The Mill yard has four Goblin Warriors with one kit and three wolves with none (`s3_mill_yard.json`).

## 3. Requirements

Numbered so the variants can say which they meet.

- **R1. Own things in plain words.** The hero's sheet says what is on them and what is in the pack, in «ты», with no "(в руках или на себе)" after every item and no item ids.
- **R2. Counts that matter, once.** Potions and other things that run out say how many are left, on the sheet and (already) in the dock. Coin stays one line.
- **R3. A foe is what you see** (only if a variant shows it). A player can learn what a foe visibly has: its armour, weapons, shield and worn piece. Never its Armour Class, Hit Points, stat block or what it keeps in a pouch (Rule 3; `carries` stays the DM's).
- **R4. No natural weapons in a list.** A bite, a claw or a slam is not a thing someone carries; a wolf "has" nothing to list. A creature with nothing to show says so in words, not with an empty list.
- **R5. One name everywhere.** The name on a foe's card, in the dock's target, on Who's where and in the Narrator's prose is the same, from one place (`SeatNames`). The kit never becomes the name.
- **R6. Companions like foes.** What a companion visibly carries is shown as a foe's is, never their sheet (Rule 3: no player sees another player's sheet).
- **R7. The dock stays as decided.** Nothing about kit is added to the fight dock (decisions 32 and 33 just thinned it).
- **R8. Nothing added to a creature.** No new things on creatures in content without Stas's yes (2026-12-04). This design shows what the engine already has; the worn piece is 0114's.

## 4. Three variants

### A. The sheet, and the Narrator for the rest (recommended)

- The hero's sheet gets its things as three labelled lines in the table's `/sheet` text, which the app already draws as a label over its parts: «При тебе» (equipped), «В мешке» (carried), «Кошелёк». The sheet moves to «ты» in the same PR.
- Companions' and foes' things stay in the prose, from the record: 0114 §3.4's kit line (Proposed, not built) gives the Narrator each foe's kit in a fight's wakes; A widens it to the party, in every wake where it is asked, so «Чем вооружена Ильза?» is answered from her sheet and not invented (Lev: one of four bench runs called `get_sheet`; unprompted, the model invents).
- Beasts get their number in words (question 2): «первый волк», «второй волк», and the Narrator calls an undressed beast by the same words, never by a mark the lists don't hold.
- Meets R1, R2, R5, R7, R8. R3 and R6 only through the Narrator.
- Cost: one `table:` PR for the sheet (seat text, `ru` and `en`, goldens re-pulled); one `table:` PR for the kit line and the ordinal names (prompt, `SeatNames`, a test with no model). No contract change, no app change beyond the goldens.

### B. What you can see (drawn, not recommended now)

A, plus a short "You can see" line for anyone who is not the hero.

- **Contract (Rule 1, additive):** `CreatureObserved` gains `kit: [{id, name}]`: the creature's equipped items, natural weapons left out (R4), worn pieces from `dress` included. A new row in protocol §5: equipped items, yes for every viewer; carried items, owner and DM only. AC, HP and `carries` stay where they are.
- **Who's where:** a tap on a creature's label opens a small card (sheet, medium detent): the name in Literata, the band word, and "You can see: leather armour, a scimitar, a shield, a shortbow." / «Видно: кожаный доспех, сабля, щит, короткий лук.» A wolf's card: "Nothing in its hands: teeth and claws." / «В лапах ничего: зубы и когти.»
- **People:** a companion's card gets the same line under `look`.
- **Not on People:** foes stay off People. People is who the company knows; a goblin met in a fight is not a person met (the face-once-met rule stays a person's).
- Meets R1 to R8, but Lev's read (§8) found nothing that reads the kit: no move uses a foe's gear, and `loot` never moves worn or wielded gear (protocol §4.9), so the card shows a bow nobody can take. The yard would get seven cards: four identical lines and three "nothing in its paws". Vera did not believe the goblin's list: "a small goblin carrying a sword, a shield and a bow all at once. How does he hold them? It sounds like a list from a warehouse." Parked until something reads the kit: gear that can be taken, a move that uses it, or kits that differ within a kind.
- Cost: `table:` contract PR (crate, fixture, changelog, `npm run gen`, projection, leak scan), `table:` seat PR (A's sheet lines, the names), `app:` PR (the card, the People line, goldens).

### C. A bag of its own

B, plus a «Сумка» part of the sheet where each thing opens to one line of what it is for, a potion can be given or drunk outside a fight, and after a fight the fallen's `loot` is offered as a list.

- Meets everything and answers «обыскиваю тело».
- Cost: loot at the seat (format 2 is DM-only today), a `give` move outside fights, our own one-line text for every item (Rule 7: no SRD prose copied as flavour), Vera on each. Loot was out of the Demo Run's scope; reopening it is a goal change. Recommended later, not now.

## 5. Would it answer the table? (scope litmus)

Six things Stas would type, or tap, in a game:

| Phrase | A | B | C |
|---|---|---|---|
| 1. «Сколько у меня зелий?» | yes, sheet | yes | yes |
| 2. «Бью того, что в олимпийке» | yes once 0114 is built (the name) | yes | yes |
| 3. «Что у него в руках?» | through the Narrator, from the kit line | yes, on the card | yes |
| 4. «Чем вооружена Ильза?» | through the Narrator, from the widened kit line | yes, People | yes |
| 5. «Дай Ильзе зелье» | yes, the dock's potion names her | yes | yes |
| 6. «Обыскиваю того, что упал» | no | no | yes |

A 3 of 6 on screen, 5 with the Narrator once the kit line is built; B 5 of 6; C 6 of 6. A passes the litmus (3 or more) on the screen alone; B buys two answers the Narrator already gives.

## 6. Questions for Stas

1. **Variant.** A (recommended: the sheet in three lines and «ты»; the Narrator answers what others carry from the record, widened to the party), B parked until something reads the kit, C later (loot of the seat reopens scope).
2. **Two or three wolves.** #597 already says a beast is told apart by a mark of its body as the scene's text gives it; the yard's text gives the wolves none, and nothing may be added without your yes. So the seat and the prose need one shared word. Options: (a) the number in words, «первый волк», «второй волк», «третий волк» in the lists, and #597's paragraph gains one clause: a beast the scene's text gives no mark is called by the same word as the lists (recommended: Vera picked it, "«Первый волк» in the story and on the button are the same animal for me, «волк 1» is not"; Lev asked for exactly this rule); (b) digits as today; (c) you give the yard's wolves marks in the scene's text (#597 allows it), and the seat learns them the way 0114 teaches it a worn piece, which is a look stored as an item.
3. **Where things sit on the sheet.** «При тебе» and «В мешке» right under the health row, before the numbers (recommended: what Vera reads first), or where equipment is now, near the end.
4. **Who still has a potion.** A companion's potions are carried, so only its owner and the DM see them (protocol §5). Keep it so, and a companion says it aloud when asked (recommended), or show allies each other's potion count (a Rule 3 row).

Not a question here, but found: 0114 §8 asks whether a worn piece may be looted; protocol §4.9 says worn and wielded gear never changes hands. A yes there needs an engine change too.

## 7. Rules this touches

| Rule | How |
|---|---|
| 1, contract first | A changes no contract. B adds `kit` to `CreatureObserved`: crate, protocol §5 row, fixture, changelog, `npm run gen`, before any server code. Additive. |
| 3, visibility | A shows a player only their own sheet; the kit line goes to the Narrator alone. B: equipped items are what the characters see. Lev's limits if B is ever built: fights only (the reeve's card would say "a club" on the village green, a stat-block artefact), armour, shield, weapon and 0114's four slots only, words on the wire and no registry ids (an id makes the guess a lookup), and the natural-weapon filter needs a core flag (`wolf_bite` is an ordinary item, 0 lb and 0 GP), a Rule 6 PR. A player view still carries no AC, HP, stat block or `carries`. The item's name can let someone who knows the rules guess an Armour Class (chain mail); the same is true of the Narrator's prose today. |
| 4, the engine rolls | No roll, no number. |
| 7, content | Item names are core's and our `ru` words; C would need our own descriptions. |
| 0114 | A widens its kit line (§3.4) to the party. B shows its worn piece in `kit`. Question 2(c) would widen `dress`. |

## 8. Read by

**Vera** (the `vera` agent, 2026-12-05, two rounds; she read only the screens). Round 1 had A's sheet, B's goblin and wolf cards and B's companion line, in Russian and English.

> Smiled at: «Гоблин в олимпийке». A goblin in a nineties tracksuit jacket, straight from a courtyard in 1996, and I laughed out loud.

> «кожаный доспех, сабля, щит, короткий лук»: a small goblin carrying a sword, a shield and a bow all at once. How does he hold them? It sounds like a list from a warehouse rather than a creature I'm looking at.

> «В лапах ничего: зубы и когти»: teeth aren't in paws. [...] It made the wolf a stage prop for a moment.

> The goblin's title says «олимпийка» and then «Видно: … олимпийка» says it again. [...] The cloak twice in three lines.

> «Волк 2»: yes, it bothers me. [...] A number turns a live animal into a sticker on a board.

On the word: «При нём» is what a Russian writer would use; «Видно» is "flat, like a police report"; for a wolf neither fits. Outside this design she stopped at «Защита 19» ("nineteen out of what?"), «Шаг за ход 30 футов» ("sounds like a translated manual") and the band word «в ранах» ("sounds like covered in wounds, almost dying; a Russian would say «ранен»"). Those are the sheet's numbers and the table's band words, not this design's; listed for Stas.

Round 2 had the wolves as digits and as ordinals, and A's sheet:

> Я бы оставила Версию 2. «Первый волк» в рассказе и «первый волк» на кнопке для меня один и тот же зверь, а «волк 1» уже нет.

> «второй», «третий» для меня просто порядок в очереди, а не звери [...] рассказчик о них ничего не говорит.

> Когда в конце остаётся просто «волк», это звучит правильно.

What changed because of her: B is not recommended; the wolves get ordinals (question 2a). The second and third wolf are still empty to her until the Narrator tells them, which is the Narrator's work, not a name's.

**Lev** (the `lev` agent, 2026-12-05) read the draft that recommended B:

> The split. Right, and the yard proves it [...] But the kit list is a difference nobody reads.

> Pick A; B's field is not worth it yet. [...] B earns its field when something reads it: gear that can be taken, a move that uses it, or kits that differ within a kind.

> Wolves: (a), numbers. [...] Add a testable rule: prose calls an undressed beast by its number («первый волк»), never by a mark the lists don't hold.

> Missed: the thing a player actually wants from a companion's gear is "who still has a potion". That is carried, so B hides it.

What changed because of him: the recommendation moved from B to A with the kit line widened to the party; his Rule 3 limits on B went into §7; his potion question is question 4; the People kit line and the foe card are cut from the recommendation (drawn on the canvas for comparison only).

**References** (2026-12-06, Stas asked for other text and mobile RPGs and roguelikes): https://claude.ai/artifact/1wVyZKyMCGuMJ84ZnWFMQW. No game there shows a foe's gear on a card unless that gear differs between foes and can be looted (Caves of Qud, NetHack); text games keep the hero's list short and free of numbers (80 Days, Roadwarden); interactive-fiction authors prefer "old wolf" and "lean wolf" over numbers, which makes a body word from the scene's text, where Stas writes one, the step after the ordinal (question 2).

## 9. PRs if A is picked (rows only after Stas's yes)

| PR | What | Lowest layer that tests it (decision 0080) |
|---|---|---|
| 1 `table:` | The sheet's things in three lines, «ты» on the whole sheet; app goldens re-pulled | a test with no model (seat text, goldens) |
| 2 `table:` | Beasts by their number in words (`SeatNames`, both languages, cases where a line declines the name); the kit line for foes and the party in the Narrator's wakes; the prose rule for undressed beasts. Built with or after 0114's PR 1 | a test with no model (names, wake text); then a yard fight on seed 101 with Dina on the names |

If B is picked later: a `table:` contract PR (`kit` on `CreatureObserved`, fights only, words only, a core flag for natural weapons) and an `app:` PR (the card from Who's where).
