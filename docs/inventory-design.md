# What heroes and foes carry: requirements and screens

- **Status:** Proposed, 2026-12-05; revised 2026-12-06 after Stas rejected the first draft's foe part ("no foe card, the gear is one list"); his answers to questions 1 to 4 folded in the same evening, C picked (§4); questions 5 and 6 answered 2026-12-10. Every question is answered; rows follow Stas's read of §4.
- **Asked by:** Stas, 2026-12-05: «А что там по инвентарю героев и противников, давай напишем требования и UI design и включим как часть истории с неймингом гоблинов волков».
- **Drawn on:** the canvas, page "Carry", in the table's current frame (top bar, dock and tab bar as glass over bare paper; the sheet is paper, as `OverlaySheet` draws it): https://claude.ai/artifact/QdTgMytUhzNxjBbZvYmtXw#page-carry (first row: the sheet today and the 2026-12-05 draft, A superseded and B dropped; second row: C, the bag).
- **Builds on:** table decisions 0114 (the Narrator dresses nameless foes, `dress`) and 0115 (a scene is text and the Narrator stands it), both merged 2026-12-05; 0115 is built (MAP-45, table #604), 0114 is not; table #612 (a foe alone of its kind loses its number) and #620 (English names creatures, never handles); this repo's `picture-book-design.md` and `picture-book-spec.md` (the sheet opens from the hero's portrait; People shows a face only once met).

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
- What a scene creature `carries` (coin, and items by registry id) is the DM's alone until `loot` (protocol §4.10, decision 0035). The game's DM tool takes `carries` only from the pack's list, so the Narrator never names it.
- `loot` moves only what is carried in a pack: worn and wielded gear never changes hands (protocol §4.9).
- Core equips every slot at once: a goblin holds its scimitar, its shield and its bow together. "In hand" is not modelled; only the last action's weapon is known.

### 1.1 What Stas decided on 2026-12-04

The foe part of this design stands on one evening's thread about fight narration (2026-12-04), which produced table #597, decision 0114 and decision 0115. His words there:

1. Foes are told apart by what they carry and wear: «идентифицировать не только через место но и инвентарь и одежду».
2. Nothing is added to a creature without his word: «Стоп кто разрешил добавлять им вещи».
3. «Внешность отдельным полем существа - точно нет»; «Карманы по таблице Trinkets - Пока не надо»; «Одежда как предмет - Делаем»; the Narrator gets what a foe has now.
4. «Рассказчик по рекомендациям из сцены. [...] только текст а работа рассказчика эти сцена описывать и он уже может подстаиваться и сцену под ситуацию и ситуацию под сцену».
5. A scene with no clothing line: «может ставить все что имеет смысл для сцены».
6. «Давай сразу Б»: the Narrator stands the scene itself (0115).

And on 2026-12-06, on this design: «если задача Расказчика создавать сцену то он тут сам должен описать, Лучник в котелком на голове и желтыми зубами - и тогда мы можем его звать и гоблин и котелок и зеленозубый как в целом удобно будет самому рассказчику, инвентарь вторичен и служит повествованию, а еще это сразу дает нам лут. У него палка и шапочка из фольги в кармане». Parts of this went beyond the 12-04 decisions; they were questions 1 to 3 in §6. His answers (2026-12-06): pockets «так»; several names «не так - ничего не меняем»; loot of a worn piece «не уверен», then, after the pros and cons in §6, «Да берем "вещь которую надел Рассказчик"».

### 1.2 The rules already in force

Nothing here replaces these; the design only fills the gaps between them (Stas, 2026-12-05: «Там же целый свод правил был по именованию по местам и инвентарю, мы его потеряли?»).

| Rule | Where it lives (table `main`) | What it says |
|---|---|---|
| Name as the characters know it | `game/prompts/dm.md`, narration part | "Name creatures the way the characters know them: by the mark the scene gives them, or the name an NPC gave." |
| A foe's mark, and when to say it | `dm.md` `# fights`, table #597 (merged 2026-12-05) | A foe with no name of its own is told apart by a mark: what it wears or carries, or for a beast a mark of its body, as the scene's text gives it, never a thing added. Mark or place only when it first shows, after it moves, or when two of a kind could be confused; otherwise "he", "that one", "the other". A place is never a foe's name. 0114 §3.5 rewrites this paragraph when it is built. |
| One thing, one name | `dm.md`, voice part | Once named, it keeps that word, is "it", or goes unsaid; never a synonym for variety. |
| Nothing added to a creature | Stas, 2026-12-04; #597 | No things, clothes or marks on creatures in content without his yes. |
| The Narrator dresses foes | decision 0114, `docs/design/foe-clothing-design.md` | `dress{handle, slot, name}` puts one worn piece (headwear, cloak, gloves, boots) on a nameless foe, no effect, no value; from the scene's line, or whatever makes sense for the scene. The piece becomes its name at the seat; each fight wake gives the Narrator every foe's kit. Open there: may a worn piece be looted. |
| The Narrator stands the scene | decision 0115, `docs/design/text-scenes-design.md` | The Narrator places a text scene's creatures with `place_creature`; "the name given at placement is what the seat's lists call the creature"; `dress` follows the placement. |
| The seat's names | table #612, #620 | A lone foe of its kind has no number; English names creatures, never handles. |
| People | `registries-and-picture-book-design.md` (decision 0101), MAP-38 (`npcs.json` `names`), decision 0116 (titles on the person), Stas's naming rule (short names a non-native speaker can say, a different first letter each, one worn anachronism of clothing) | A person's forms are the only words the story underlines; a face only once met. |

Today, with 0114 not built and the Mill yard still a scene written as data, the yard's text gives its goblins one shared mark (green teeth) and its wolves none, so the Narrator has the place once and "the other", and the seat has «гоблин 3» and «волк 2».

## 2. A foe is the Narrator's

A foe reaches the player the way a person in a novel does: the Narrator stands it in the scene and says what it looks like, what it wears and what it holds. The things are there for the story: they give the foe its name, the Narrator something true to tell a miss by, Dina something to check against, and, once a foe falls, something to take.

- **Who makes it.** The Narrator, when it stands the scene (0115): it places the foe with a name («лучник»), dresses it with one piece (0114: «в котелке»), and tells the rest in words («с жёлтыми зубами»). Teeth, scars and the like stay words: a look field on a creature is ruled out (§1.1, 3).
- **What is under it.** The stat block's Gear line (leather armour, scimitar, shield, shortbow) is the same for every Goblin Warrior, so it never names one and is never shown as a list. It stays the engine's, for AC and attacks, and reaches the Narrator in 0114's kit line next to the worn piece.
- **The name on the buttons.** The placement name and the piece: «лучник в котелке». A beast gets the Narrator's body word at placement («старый волк»). Where nobody named a creature (a scene still written as data), the seat falls back to kind and number, said as a word: «первый волк» (Vera's pick, §8).
- **What the player sees of a foe.** The Narrator's prose and the name. No foe card: what matters is what the Narrator said, and the buttons already carry the name (B, §4.4, is dropped).

## 3. Requirements

Numbered so the design can say which it meets.

- **R1. Own things in plain words.** The hero's sheet says what is on them and what is in the pack, in «ты», with no "(в руках или на себе)" after every item and no item ids.
- **R2. Counts that matter, once.** Potions and other things that run out say how many are left, in words («два»), on the sheet and (already) in the dock. Coin stays one line.
- **R3. A foe is what the Narrator told.** The player learns a foe from the prose, when it first shows. Never its Armour Class, Hit Points or stat block (Rule 3), and never what it keeps in a pocket before it is searched.
- **R4. What the Narrator says it has, it has.** Every piece and thing the Narrator gives a foe is recorded by the engine (`dress`, and the pockets of question 2), so the kit line, Dina's check and `loot` agree with the prose. Nothing it has is invented in prose alone.
- **R5. One name on the seat.** The dock's targets, Who's where and the engine's lines on the seat say one name for a creature, from one place (`SeatNames`): the placement name and the worn piece. The prose follows `dm.md` as it stands (#597 and "one thing, one name", question 3).
- **R6. Companions from their own record.** What a companion carries is told by the Narrator or the companion from the record, never shown as their sheet (Rule 3: no player sees another player's sheet).
- **R7. The fight dock stays as decided.** Nothing about kit is added to the fight dock (decisions 32 and 33 just thinned it); in a fight the sheet's things open to their line and offer no buttons.
- **R8. Nothing added in content.** No new things on creatures in a pack or scene without Stas's yes (2026-12-04). What the Narrator gives at the table is 0114's piece and pocket things (question 2).
- **R9. What is taken is shown.** A thing a hero takes from a fallen foe appears on the hero's sheet under «В мешке» by the name the Narrator gave it («шапочка из фольги»), with no id, and opens to where it came from.
- **R10. A button is the hero's words.** Every button of the bag sends a sentence as the hero's own move («Обыскиваю павших.», «Пью зелье лечения.», «Отдаю Ильзе зелье лечения.»); the Narrator resolves it with the engine's commands and tells it. No button changes the game by itself.
- **R11. A thing's name stands alone.** A piece the Narrator puts on is named so it reads as a thing in a pack, away from the foe it named: «шляпа-котелок», not «котелок» (Vera read a bare «котелок» in the pack as a cooking pot, §8).

## 4. The design: C, the bag (Stas picked it, 2026-12-06)

Stas, 2026-12-06 23:55 UTC: «"C прямо сейчас" конечно!». Drawn on the canvas, page "Carry", second row: https://claude.ai/artifact/QdTgMytUhzNxjBbZvYmtXw#page-carry.

### 4.1 Foes

As §2: the Narrator places, names and dresses each foe and fills its pockets with things of no use and no value (question 2); the engine records them; the placement name and the piece are the name on the buttons; 0114's kit line gives the Narrator each foe's kit in a fight's wakes, widened to the party so «Чем вооружена Ильза?» is answered from her sheet and not invented (Lev: one of four bench runs called `get_sheet`; unprompted, the model invents). No foe card.

### 4.2 After a fight: search the fallen

- Out of a fight, while the party is still in the place where foes fell (dead, at 0 Hit Points, or surrendered: `loot`'s own rule, protocol §4.9) and the hero has not searched yet, the dock holds one line above the field: «Обыскать павших» / "Search the fallen", with a search mark. One line for all the fallen, not one per body: the seat can't tell who carries anything (`carries` is the DM's until `loot`), and a line per body would offer «Обыскать волка».
- A tap sends «Обыскиваю павших.» as the hero's words (R10). The Narrator calls `loot` with the hero as actor on each fallen foe that carries something and tells what was found; a body with nothing is told in words ("the wolves have nothing but teeth").
- What `loot` takes: everything a body carries in its pockets and the piece the Narrator put on (question 1). A stat block's weapons and armour stay on the body. `loot` takes all of one body at once; picking single things off it would be an engine change and is not in this design.
- Under the Narrator's line a quiet line names what moved into the hero's pack, from the engine's public `ledger` entries (`reason: loot`): «В мешке новое: палка, шапочка из фольги, шляпа-котелок» / "New in your pack: a stick, a foil cap, a bowler hat", with a bag mark. A tap opens the sheet at «В мешке».
- The line goes when the hero has searched, when the party leaves the place, or when a fight starts. The player can always type it instead («обыскиваю того, в котелке»).

### 4.3 The sheet: things that open

- Under the health row, three groups: «При тебе» (equipped), «В мешке» (carried), «Кошелёк» / "On you", "In your pack", "Purse" (question 5). The whole sheet in «ты».
- Every thing is a row that opens in place to one line of what it is for, in our own words (Rule 7: never the SRD's text), and, out of a fight, its buttons:
  - a potion: «Затягивает раны. Выпей сам или влей раненому, если он рядом.»; «Выпить» only while the hero is hurt (decision 33's rule for healing), «Дать…» always;
  - a weapon, armour, a shield: its line only. Worn and wielded gear never changes hands (protocol §4.9: `give` answers `not_carried`), and the sheet offers no «Снять», so it gets no «Дать…»;
  - a thing taken from a foe: where it came from, then whether it helps: «Нашлась в кармане у гоблина в котелке, во дворе мельницы. В бою не поможет.»; «Дать…». The origin comes from the `ledger` entry that moved it (who it was taken from, the place then).
- «Дать…» opens a small panel: «Кому отдать зелье лечения?», the party with their face, name and health word («ранена, рядом», «без ран»), and «Не отдавать». A pick sends «Отдаю Ильзе зелье лечения.» (R10); the Narrator moves the hero within reach and calls `give` (or, for a potion poured into someone hurt, the potion's own option).
- In a fight the rows open to their line only (R7): the dock's potion line stays the one way to drink or pour a potion there.
- Equipped things offer no «Снять» and the hero wears nothing taken from a foe: putting a goblin's piece on is not in this design.

### 4.4 What was dropped

- **A** (the sheet in three lines, loot only by typing): its sheet and the Narrator's part are inside C; C adds the opening rows, the buttons and the search line.
- **B** (a foe card from Who's where showing the stat block's Gear): the same list for every goblin, which Vera called "a list from a warehouse" and Lev "a difference nobody reads"; with foes made by the Narrator, the prose already says what a foe has. Kept on the canvas for comparison only.

## 5. Would it answer the table? (scope litmus)

Six things Stas would type, or tap, in a game:

| Phrase | C |
|---|---|
| 1. «Сколько у меня зелий?» | yes, the sheet |
| 2. «Бью того, что в котелке» | yes once 0114 is built (the name) |
| 3. «Что у него в руках?» | in part: the Narrator says what the foe carries from the kit line (scimitar, shield, bow, the piece it wears), and which one is in its hand only from the weapon of its last attack. "In hand" is not modelled (§1) and no PR here adds it. |
| 4. «Чем вооружена Ильза?» | yes, the Narrator from the widened kit line |
| 5. «Дай Ильзе зелье» | yes, the sheet's «Дать…» out of a fight, the dock's potion line in one |
| 6. «Обыскиваю того, что упал» | yes, the search line or typed, once the pockets and the worn-piece loot land |

5 of 6, and 3 in part: 1 and 5 on the screen today's engine can serve; 2, 4 and 6 once 0114 and the loot change are built.

## 6. Questions for Stas

1. **Loot of a worn piece.** Answered 2026-12-06, «Да берем "вещь которую надел Рассказчик"»: a piece the Narrator put on comes off a fallen foe with `loot`; the stat block's weapons and armour stay on the body. The case as it was put to him:
   - For: the player called the foe «тот, в котелке» all fight, and «забираю котелок» is the first thing they will type; a refusal looks odd next to a foil hat taken from the same goblin's pocket. No effect and no value, so no balance or economy moves. Cheap beside the pockets: one engine PR (0114's PR 2).
   - Against: it changes an engine rule (protocol §4.9: nothing worn or wielded changes hands), and the next question is «а лук?», «а щит?», so a line is needed: only what the Narrator put on comes off, the stat block's weapons and armour stay on the body; the Narrator holds that line and the player can't see it. Clutter: four goblin pieces plus their pockets on one sheet after the yard. Nothing in the game reads a taken piece yet: it is flavour, as the pockets are.
   - Recommended and taken: yes, only for a piece the Narrator put on, in one PR with the pockets.
2. **Pockets.** Answered 2026-12-06, «так»: the Narrator fills a foe's pockets too (reverses 2026-12-04 «Карманы по таблице Trinkets - Пока не надо» and widens 0114's exception). Within 0114's limits: things with no effect and no value; no coin, potion, key or weapon from the Narrator (coin stays authored, as MAP-37's pay does).
3. **Several names in the prose.** Answered 2026-12-06, «не так - ничего не меняем»: the buttons hold one name and the prose keeps `dm.md`'s rules as they are (#597's "he, that one, the other"; "one thing, one name"). 0114 §3.5's rewrite of the `# fights` paragraph stays as that design has it.
4. **Variant.** Answered 2026-12-06, «"C прямо сейчас" конечно!»: §4.
5. **Where things sit on the sheet.** Answered 2026-12-10, «да»: the three groups right under the health row, before the numbers.
6. **Who still has a potion.** Answered 2026-12-10, «не показываем»: a companion's potions stay its own and the DM's (protocol §5); the «Дать…» panel shows health words, not potions, and a companion says what it has when asked.

The first draft's question on wolves (ordinals, digits or marks) is closed by 0115: the Narrator's placement name is the seat's name, and the ordinal word is only the fallback for a creature nobody named.

## 7. Rules this touches

| Rule | How |
|---|---|
| 1, contract first | The engine contract changes only in 0114's PR 2: `dress`; pocket things the Narrator names (`CarriedItem` holds only a registry id today, so a named thing with no effect, or overlay records, is that PR's choice) and the DM tool's `carries` opened to the Narrator; `loot` moving a piece the Narrator put on, which changes protocol §4.9's meaning (CHANGELOG line, fixture), a stat block's gear still never moving. The seat wire (the table's, WIRE_HASH) gains additive fields: each thing's line and origin on `SeatSheet`, the search line, the quiet found line; app goldens re-pulled. |
| 3, visibility | The hero sees only their own sheet; the «Дать…» panel shows companions' faces, names and health words, which the seat already shows. Pockets stay unseen until `loot` (protocol §5); the search line exists for any fallen foe, so it tells nothing about who carries what. |
| 4, the engine rolls | No roll, no number. |
| 7, content | Each registry thing's line is our own text in `ru` and `en`, never the SRD's; a Narrator-made thing's name is the Narrator's words. |
| 0035, protocol §4.10 | 0114 already lets the Narrator give a worn piece; question 2's yes widens that to pocket things, with coin and goods of value still authored. |
| 0114 | Its kit line (§3.4) widened to the party; question 1 answers its §8 question 1; R11 adds a rule for `dress`'s `name`. |
| 0115 | The placement name is the seat's name; beasts rely on it. |
| #597, `dm.md` voice | Unchanged (question 3); 0114 §3.5's own rewrite of the `# fights` paragraph stands. The Narrator's prompt learns what the bag's sentences mean (R10): search with `loot`, give with `give`, drink with the potion's option. |
| Scope | Loot and shops were out of the Demo Run (closed, decision 0059). C brings loot to the human's seat; shops stay out, and nothing taken has a value. A table decision record goes with the first table PR (amends 0114 and 0035). |

## 8. Read by

**Vera** (the `vera` agent, 2026-12-05 and 2026-12-07, three rounds; she read only the screens). Round 1 had A's sheet, B's goblin and wolf cards and B's companion line, in Russian and English.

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

What changed because of her: B is dropped; the ordinal word is the fallback name. The second and third wolf are still empty to her until the Narrator tells them, which the revision gives to the Narrator: it names a beast when it stands it.

Round 3 (2026-12-07) had C in Russian, screen by screen: the search line after the fight, what was found and the quiet line, the sheet, a potion opened with «Выпить» and «Дать…», the give panel, a foil cap opened with two endings, and the sheet in English.

> Где я стала пассажиром: нигде. Кнопка «Обыскать павших» была одна, но я и сама бы это сделала, так что я её не просто нажала, а выбрала.

> «котелок». Тут я споткнулась. «Гоблин в котелке» я прочла как шляпу. Но в мешке одно голое слово «котелок», и я вижу кастрюлю для каши.

> «В бою не поможет». Она говорит только о драке, а остальное оставляет открытым. Тогда понятно, зачем я таскаю эту шапочку [...] «Пользы от неё никакой» звучит живее [...] но после неё вещь хочется выбросить.

> Улыбнулась я два раза: «У волков ничего нет, кроме зубов» и «шапочка из фольги, сложенная вчетверо».

Her disbelief was in the sample prose, not the screens (a goblin "by the woodpile" then "face down in it", a bowler that rolls away only when searched, a lamed wolf that "walks" off); the canvas's sample now has him by the woodpile, the hat under him and the wolf running on three legs. She stopped again at «Защита 19», «Шаг за ход 30 футов» and «уровень 2», outside this design. What changed because of her: R11 («шляпа-котелок» in the pack), «В бою не поможет» kept.

**Lev** (the `lev` agent, 2026-12-05) read the draft that recommended B:

> The split. Right, and the yard proves it [...] But the kit list is a difference nobody reads.

> Pick A; B's field is not worth it yet. [...] B earns its field when something reads it: gear that can be taken, a move that uses it, or kits that differ within a kind.

> Wolves: (a), numbers. [...] Add a testable rule: prose calls an undressed beast by its number («первый волк»), never by a mark the lists don't hold.

> Missed: the thing a player actually wants from a companion's gear is "who still has a potion". That is carried, so B hides it.

What changed because of him: A with the kit line widened to the party; his potion question is question 6; his testable rule (prose never uses a mark the lists don't hold) is #597's rule, which stays (question 3). Lev has not read the revision; Vera read C (round 3 above).

**References** (2026-12-06, Stas asked for other text and mobile RPGs and roguelikes): https://claude.ai/artifact/1wVyZKyMCGuMJ84ZnWFMQW. No game there shows a foe's gear on a card unless that gear differs between foes and can be looted (Caves of Qud, NetHack); text games keep the hero's list short and free of numbers (80 Days, Roadwarden); interactive-fiction authors prefer "old wolf" and "lean wolf" over numbers, which is what a Narrator-given body word at placement gives.

## 9. PRs for C (rows only after Stas reads this)

| PR | What | Lowest layer that tests it (decision 0080) |
|---|---|---|
| 1 `table:` | 0114's PR 2 widened: `dress`; pocket things from the Narrator on `place_creature`; `loot` moving a piece the Narrator put on, never a stat block's gear; decision record (amends 0114, 0035; loot at the seat). Contract first (Rule 1) | a test with no model (fixture replay) |
| 2 `table:` | 0114's PR 1 and PR 3: the kit line widened to the party; the ordinal fallback in `SeatNames`; the Narrator's prompt for the bag's sentences (R10) and `dress` names that stand alone (R11) | a test with no model (names, wake text); then a yard fight and search on seed 101 with Dina on names and things, Vera on the lines |
| 3 `table:` | The seat: the sheet in three groups and «ты»; `SeatSheet` lines and origins in `ru` and `en`; the search line and the found line from `ledger` | a test with no model (seat data, goldens) |
| 4 `app:` | The bag on the sheet: rows that open, «Выпить» while hurt, «Дать…» panel, buttons that send the hero's words; the search line in the dock; the found line in the story; goldens from PR 3 | a test with no model (reducer goldens, screen snapshots light and dark against the canvas); then Stas plays the yard on the iPhone |
