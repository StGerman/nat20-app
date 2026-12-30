# Who's where as a small model of the place: the screen and how it is built

- **Status:** Proposed, 2026-12-30. No code, no task rows and no paid pictures until Stas says ok to this document; §9 holds his open choices.
- **Asked by:** Stas, 2026-12-29: «может быть даже принести чуть-чуть 3D в разде "кто где"», then, on the first prototype, «изометрия заметно качественней».
- **His picks, 2026-12-30:** painted cut-out figures («Краска»); friend, foe and you told by the outline («Контур»); ground by the place, the Mill's yard as sparse stone («Редкий камень»); real shadows («Тени»); the time of day by the scene. In the evening, on the living page: a **meadow** around the yard («Луг»), which replaces the table with its checked cloth, mug and pen that he had picked that afternoon; soft light from the sky as well as the sun («Рассеянный»); mist only in the distance («Вдали»); the camera at 52 degrees. Dropped: 3D miniatures, plaster, portraits on stands, marks on the base only or over the whole figure, the table and its cloth, walnut, the circle of light.
- **Drawn on:** the living page, https://claude.ai/artifact/B3TcDfmf8YohErDfjJCbDP, which opens on his picks, and before it the options lab, https://claude.ai/artifact/BWKnepGQ38qxiFoNpN46dz (both private to Stas). The canvas gets its page when he accepts them (§10).
- **Builds on:** `picture-book-design.md` §7.3 (today's page), decisions 43 and 68; nat20-table's place records (`docs/design/registries-and-picture-book-design.md`), its `CON-123`, and the seat wire. Checked on app `master` 69dd9f4 and table `main` d7868b6.

## 1. Summary

Today Who's where is a flat painted plan with round faces on it. It becomes a small model of the place: houses, hedges and piles stand up from the ground, a meadow runs on past the yard into the mist, the people are painted cut-outs on round bases who turn to face each other, and everything throws a shadow from the scene's own sun or lamps. One button looks at the same model from straight above, where a crowded fight reads best.

What the page knows does not change. Positions, names, the reach ring, a heard sound and who noticed it all come from the table as they do now; the model is a picture of them. No rule of the game is added.

This is the rework that decision 43 and CON-123 wait for ("6 together with the rework of the plan that we planned before v1 closes"), if Stas agrees (§9, question 1). Following a whole fight here with one changing caption is the step after it, on top of it.

**Would Vera get through this alone?** To read it, yes. She read the screens blind four times (§8). The first time nine things stopped her, and the rules marked V in §4 come from those. The fourth time, on the living page, she placed every friend, every foe and the one out of the fight from the side view alone, and for the first time said who was aiming at whom. What she does not believe yet is how people stand in a fight, as if "on parade": that is what the poses of §6 are for. The view from above stays one tap away and is remembered (§9, question 2).

## 2. What Stas would ask of it (scope litmus)

| What he would type at the table | With this design |
|---|---|
| «Где волки?» | On the model, or named at the edge of the screen with an arrow. |
| «Этот волк мёртвый или нет?» | He lies on his side, faded, with no outline, and his name says "down". |
| «Далеко до гоблина?» | A tap on him says his name and the feet. |
| «Я туда дойду?» | The ring on the ground, with its words on it. |
| «Где дверь мельницы?» | The mill stands there, its door in the wall and named. |
| «Могу спрятаться за поленницей?» | Not this design. The pile stands at its true height, but whether it stops a blow is Walls and cover. |
| «Бей того, что слева» by a tap | Not in this step (§9, question 5). |

Five of seven.

## 3. The screen

**The place.** The model fills the page, under the bars. A drag moves over it, a pinch goes in to three times and out until the whole place is in view. That is what answers "no black corners" (app #46): past the edge of the place the land goes on, so zooming out is allowed at last, and a foe never has to stand off the screen. North stays up; the model does not turn, because every distance and side the story tells ("north-west") would then need reading twice.

**Around the place.** Outdoors the same ground runs on past the frame: grass, the creek and the road out of the yard, hedges, rows of alders, and mist in layers between them, thicker with distance, so there is no far edge to see. Nobody walks there, and a finger cannot drag past the place itself. Indoors there is no meadow (§9, question 3).

**Two views.** A button above the dock names the view you will get: "From above" («Сверху») or "From the side" («Сбоку»). The camera rises or falls in 0.75 s at the design's own speed (decision 62), and under Reduce Motion the pictures cross-fade. From the side it looks down at about 52 degrees. From above each standing person is their painted figure's own head in a ring; whoever is down lies there whole.

**What it opens on.** You, and everyone standing within 25 ft of you, none of them cut by the edge, and otherwise as close as the phone allows. Anyone standing who is outside the view has their name on a chip at the edge, with an arrow and the feet: "↖ goblins 1–4, 35 ft". A tap on the chip goes there.

**People.** A painted cut-out on a round base, about 15% smaller than in the lab. Each is drawn from eight sides, and shows the side that faces the nearest foe still standing, or the way they walk; with no foe about, everyone faces you, the reader. Two who stand one behind the other step up to a foot apart, a fifth of a square, so that both are seen. The outline says the side: the accent for you, ink for your friends, the harm colour for foes, the line colour for the rest. A foe's name also carries crossed swords, so the side is never told by colour alone. A name stands at its own base and never over another person; "you" is placed first, and a place's name gives way to a person's. Whoever is down lies on the ground in a drawing of their own, faded, without an outline, and the name keeps the table's word: "wolf 2, down" («волк 2, вне боя»), which closes CON-85 here.

**Your turn.** The ring is still the feet the engine says you have left. Its words sit on a stretch of it you can see: "You can walk this far" («Досюда дойдёшь за этот ход»). On this page the turn pill at the top steps aside while the dock says "Your turn", so the words stand on the screen once.

**A tap on a person** opens a small card at them: the name, "down" if they are, and the feet from you. VoiceOver reads the same line, and the people as a list, nearest first, as today.

**Time and light.** Four lights: morning, day, evening, night. Outdoors the sun's side and length follow the hour, the sky lights what the sun does not reach, and the ground is darker right under a wall, a hedge or a foot; the mist takes the hour's colour. At night the lamps and doors of the place light it, figures included. Indoors the light is the room's own lamps at any hour. The dark theme shows the same model a step darker; bars and names follow the theme as everywhere. What the player must read (outlines, names, the ring) never dims.

**When something is missing** (never an empty frame, `picture-book-spec.md` E2): a place with no model shows today's painted plan with today's tokens; a person with no painted figure stands as the hero's ink drawing if they are a made hero, else as a card with their portrait, else with their initial; if the model fails to open, the painted plan stays. On the road the page is as today.

## 4. Rules (each can be checked)

| | Rule |
|---|---|
| W1 | Everyone stands where the engine has them: a base is within one foot of the position sent, and nobody changes places with a neighbour. |
| W2 (V) | A person is never see-through because something else stands before them. What is in the way gives way instead: a roof lifts off, a wall or a pile fades. |
| W3 (V) | From the side, with the recorded fights replayed, nobody standing within 25 ft of the human shows less than 40% of their figure (the numbers are in §8). |
| W4 (V) | Everyone standing is either whole in the view or named on an edge chip, never both, never neither. |
| W5 (V) | Down is told three ways: lying, faded, and by the word. A name never stands on another person's figure. |
| W6 (V) | The face from above, the face on the figure and the portrait in People are one person's. |
| W7 | The outline has at least 3:1 against the ground under it, in all four lights and both themes ([WCAG 1.4.11](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html)). |
| W8 | At rest nothing is drawn: no frame is made until a position, a size, the light or a finger changes. Grass and mist move only while somebody does. |
| W9 | The model shows nothing the seat was not sent. A creature's figure comes from the name and form this seat already sees, so a wererat in disguise stands as the person (nat20-table Rule 3). |
| W10 | Nothing in the model is a rule. No text says that a wall stops a blow or a walk until the engine knows it. |
| W11 | The mist stays past the place's edge. Inside it there is at most a thin haze at the ground, and W7 holds through it. |

## 5. What each place needs

Every prop in the fifteen place records already has a footprint and a height (42 props, none missing). What no record has is houses, walls, hedges, fences, trees, the kind of stone, and lamps: they exist only as paint on the plan. A record gains an optional `model`:

| Part | What it says | Who fills it |
|---|---|---|
| `ground` | the kind of surface by area (sparse stone, trodden earth, grass, boards, flagstones, water) | written by us; our script bakes one sheet per place from it, so no tile repeats |
| `solids[]` | one of four shapes: a **house** (footprint, wall height, ridge), a **line** (hedge, fence, wall), a **box** (pile, trough, table), a **board** (gate, wheel, tree). One that stands for an anchor names it and takes its footprint and height; the others carry their own | written by us, from the plan and the place's text |
| `skins` | the painted sides, shared between places: shingles, planks, plaster, stone, hedge | painted once each |
| `lamps[]` | where a light hangs, for night and indoors | written by us |
| `around` | what the land does past the frame: meadow, wood, road, water, or nothing indoors | written by us, from the place's text; the grass, trees, creek and mist are drawn by our code and one shared sheet |

The file is refused at load, as today's rules refuse it, when a solid leaves the frame, stands on another anchor's point, or names an anchor that is not there. Working from measured solids also ends the painted plan's drift: in the yard the painted wheel lies about 20 ft south of its record and the trough about 3 ft west.

**The hour.** A world with a clock gives it: dawn is morning, morning and afternoon are day, evening is evening, night and the small hours are night. *The Silent Mill* has no clock, so its scenes always play as day, though the wrap-up ends "at nightfall". A scene may therefore state its own `hour`; which hour each Mill scene has is a writers' change, and Zoya reads it first.

**Walls and cover** and **Rooms you can enter**, both v1.0 gates with no spec yet, need the same solids to build the engine's walls. The model comes first and they read its data later; until then W10 holds.

## 6. Who draws the figures, and what it costs

The player sees a flat painted cut-out. Behind it stands a 3D model nobody sees, used as a mannequin: it gives the same person from any side and in any pose, which eight separate drawings never do, because the image model moves a strap or a shield from one drawing to the next.

| Step | Done by | Costs |
|---|---|---|
| 1. A full painted figure from our own portrait or hero drawing | FLUX.3 Klein edit, two tries | about $0.03 |
| 2. A model from that picture | Trellis 2 | $0.30 |
| 3. A skeleton, the poses, eight sides of each | Blender, from our script, without a window | nothing |
| 4. The sheet the app loads: how light each point is, the ink line, the distance to the edge, which way the surface faces, and which zone it belongs to. **No colour in it** | our script | nothing |
| 5. Colour: one line per zone (cloth, skin, leather, metal, hair) | written by us | nothing |

So a second goblin in another shirt, or a grey wolf and a brown one, is a line of colours and not a new drawing, and the outline is worked out from the sheet at whatever width the screen needs.

**Poses.** Standing, hurt and lying. All of them follow Stas's rule for the hero drawings, a figure about to act and never mid-act («это момент перед движением а не само движение», 2026-12-26). A trial on Bren's model gave a hurt pose, down on one knee, that holds from every side; a tear under the raised arm and specks on the sleeves are still to clean. A dead wolf lies on its side: Vera took the first one, paws up, for a toy.

**Blender through MCP** ([the connector](https://academy.claude.com/tutorials/using-the-blender-connector-in-claude)) drives a Blender that is open on the same Mac. It is good for looking at one figure together and mending a face by hand. The set is made by the script, because a script does the twentieth figure as it did the first, and needs no open window. Nothing of Blender goes into the app: only the finished sheets do.

Stas sees one sample before any batch, and each batch waits for his word. Zoya reads each set against the people's `look` lines.

| Set | Figures | About |
|---|---|---|
| The Mill: Gritch, the giant rat, Osric, Bertil, Wenna new; Bren, Torva, Kit, Ilsa again from their portraits (W6). The goblins and wolves have models already | 9 | $3 |
| Skins and standing boards for all fifteen places | about 60 pictures | $2 |
| The other creature kinds in the packs | about 21 | $7 |
| The rest of the 51 people of Wend | about 48 | $16, and a little more where there is no portrait |
| Made heroes: 13 peoples, he and she, 8 looks | 208 | $69 one by one. Cheaper if a look is gear and colours over 26 shared bodies, about $9; nobody has tried that yet |

About $28 without the made heroes, where flat drawings came to $6.50: the difference is the model, and it buys the backs, the turning, the poses and the free recolouring. The first step needs at most $3. Until a made hero is painted, their ink drawing stands in, so the last line can wait. Anyone with no lying pose lies as their standing one turned on its side.

## 7. How it is built

**The renderer: RealityKit through `RealityRenderer`.** It draws a scene into our own Metal texture when we ask ([docs](https://developer.apple.com/documentation/realitykit/realityrenderer)), on iPhone and Mac alike (iOS 18, macOS 15; the app needs 26). That gives W8, and [tone mapping can be switched off](https://developer.apple.com/documentation/realitykit/realityrenderer/camerasettings-swift.struct), so painted colours stay as painted.

| Considered | Why not |
|---|---|
| `RealityView` or `ARView` | Draws all the time: a developer reports an empty still view at about 65% CPU, with no answer from Apple ([thread](https://developer.apple.com/forums/thread/817695)) |
| SceneKit | Soft-deprecated since iOS 26, and Apple says general fixes are unlikely ([page](https://developer.apple.com/documentation/realitykit/bringing-your-scenekit-projects-to-realitykit)) |
| Our own small Metal renderer | The fallback if the spike fails. The living page already runs on one sun, one shadow map, six kinds of shape and one shader, but it is code we would keep for good |
| SwiftUI layers in perspective | No real shadows, which he picked |
| three.js in a web view | The app has no web view any more: it draws its own screens (nat20-table decision 0113) |

**The shaders.** Palette, outline, light by the hour, the shade under walls and feet, and the mist are a few lines each in one Metal surface shader ([`CustomMaterial`](https://developer.apple.com/documentation/realitykit/custommaterial), iOS 15 and macOS 12 on); the swaying grass is its geometry modifier. The mist is worked out from height and distance, not marched through, so it costs one sum a pixel. People walk along a smooth curve round what stands in the way, and turn as they go.

**The spike comes first**, on the simulator and then his iPhone, with the living page's own sheets. It must show: `CustomMaterial` drawing inside `RealityRenderer`, which Apple's pages do not say either way; a shadow thrown by a card the camera does not see, since the visible one is too thin side-on to the sun; painted colours unchanged, shadows cut to a figure's outline and not its square, no frame made at rest, 60 frames a second while a finger moves, the page open within 0.5 s, and no more than 60 MB over today's page. If one of them fails, the fallback is built instead and the rest of the plan stands.

**In the app.**
- `Sources/Screen` (pure, no RealityKit): `Diorama`, built from the same `Yard`: bases, solids, light, the opening view, what gives way, edge chips, ring words, names. Every rule but W7 and W8 is tested there, with rectangles projected by the same camera.
- A new target `Sources/Diorama`: turns that into entities and textures, draws on demand, keeps its pictures in the existing art cache.
- `TableUI/WherePage`: picks the model or the painted plan, and draws names, chips, the ring's words and the card in SwiftUI over the texture, so type, Dynamic Type and VoiceOver stay the system's.
- The meadow, the trees, the grass and the shaders ship inside the app.

**On the wire** (nat20-table's seat contract, additive, Rule 1 there):
- `SeatPlace.model`: ground sheet, solids, skins and lamps as art paths and feet; sent when the place changes, like the plan.
- `SeatPlace.hour`: morning, day, evening or night. `daylight` stays as it is.
- `SeatPositions.figures`: by handle, the art path of the sheet, its palette, the height and base in feet, and where the head is. The table looks it up from what this seat may see (W9), and its art route serves only files a seat was sent.

Any new field makes a new wire: the app refuses a table whose hash is not its own (`Reduce.swift`, `greeted`), and that check stays. So the app and the table move together: the app fetches the new types right after the table's PR merges (PR 2), and his iPhone and Mac get both builds at once. The fallbacks of §3 are for a table on the same wire that has no model, figure or hour to send for this place yet.

## 8. What was checked

**Vera, blind, first mock (2026-12-30).** "Ilsa is gone, and I'd wonder whether she was dead." "'Tilt' made me think I should tilt the phone." "Why is goblin 4 half transparent on the second screen? Wolf 2 is faded because it's down. So is the goblin nearly down too?" "I have a moustache and a round, homely face standing up, and from above I'm a clean-shaven, hard-jawed stranger… This knocked me out the most." What made her smile: "the checked tablecloth under the whole yard."

**Vera, blind, second mock (same day, a fresh read).** She named every friend, every foe, the one out of the fight and the ring, but only from above: "In the first, we and the wolves are one heap."

**The recorded fights.** So I replayed the four fights among the recorded games this app is tested on: 103 moments, 462 people standing within 25 ft of the human, with the lab's silhouettes. It counts people hiding people; a house in the way is W2.

| Camera and size, the lab's flat figures | Least anyone shows | Under 30% |
|---|---|---|
| The lab's: 42 degrees, full size | 10% | 27 of 462, all in the Mill's yard |
| 52 degrees, 15% smaller | 18% | 5 |
| The lab's, with the one-foot step | 30% | none |
| 52 degrees, 15% smaller, with the step | 52% | none |

The same moments again with the eight-sided figures, each turned to the nearest foe as on the living page:

| Camera and size, eight sides | Least anyone shows | Under 40% |
|---|---|---|
| 42 degrees, full size, with the step | 43% | none |
| 52 degrees, 15% smaller, no step | 24% | 5 of 462 |
| **52 degrees, 15% smaller, with the step** | **71%** | none |

**Vera, blind, third mock: the side view alone, with the step (a fresh read).** She placed everyone, and knew the ring, the chips and the one who is down. What is still open, from both later reads, and what this design does about it:

| Her words | Here |
|---|---|
| "Is that me, the one with the blue shield? No, that's Kit. Then why is it written on his sword?" | The mock's fault: a name stands at its own base and on nobody else |
| "wolf 2, down: it is standing on four legs with its tail out … Here only the word died" | A lying pose (§6), from above too |
| "28 ft … From me? To the nearest goblin or to all four?" | Said in full by VoiceOver and on the card: "the nearest 28 ft from you". The chip stays short |
| "Two wolves at my back, and my man looks calmly off to the side"; "a group photograph with dogs" | Eight sides: everyone faces the nearest foe (§3). The poses come with §6 |
| "I want to hit a wolf, and I see no word for hitting" | Hitting stays in the dock, under "Your turn" (§9, question 5) |

**Vera, blind, the living page: two fights from the side, by day and by night (a fresh read, in Russian).** She placed everyone on both screens and said it herself: «кто свой, кто чужой, ясно». The step was not on the page yet.

| Her words | Here |
|---|---|
| «волков за моей спиной почти не видно, нашла их по подписям» | The one-foot step, on the page since: the least anyone shows went from 24% to 71% |
| «лапы кверху, как у игрушки. Убитый зверь валится на бок» | The lying pose (§6) |
| «волки рядом, а он стоит ровно, как на параде» | The poses (§6) |
| «Кит повёрнут ко мне, меч у моего плеча. Первая мысль: он нападает на меня» | **Open.** He faces the goblin beyond you. When a friend stands on the line to the foe, the figure turns one side off it; to be seen on the page before PR 4 |
| «гоблин 2 натянул лук почти мне в грудь» | The engine put him there; the model only shows it (W1) |
| The dashed line: «докуда я могу дойти. Или докуда бьют. Нигде не сказано» | The ring's own words (§3), which the page does not have yet |

**References (Nina).** Nothing she found picks a view for us. Apple asks for game text and controls that stay readable at every size ([Designing for games](https://developer.apple.com/design/human-interface-guidelines/designing-for-games)); an article on visual confusion advises figures that differ from the ground in lightness, on a quiet pattern ([Game Developer](https://gamedeveloper.com/design/how-to-reduce-visual-confusion-in-your-game)); two shipped games stand painted cut-outs in a lit 3D world ([Castlebound](https://www.creativebloq.com/features/castlebound-devs-explain-a-unique-unity-technique-behind-its-paper-mario-like-visuals), [Graveyard Keeper](https://www.gamedeveloper.com/programming/graveyard-keeper-how-the-graphics-effects-are-made)).

**Not checked.** Nothing here has run on an iPhone or a Mac: both pages are web pages at a phone's size.

## 9. Choices for Stas

1. **Is this the rework of Who's where you wanted before v1?** Recommended: yes. The Mill's five places get models before v1 and the other ten keep the painted plan until after it.
2. **Which view does a fight open on?** Recommended: from the side, as you picked, and the page remembers your last choice for fights and for walking apart. The case for "from above" in fights is Vera: it was the easier one every time she saw both.
3. **What lies around a room?** A cellar has no meadow. Recommended: the same soft mist, in the colour of that room's own dark, with the walls standing in it; nothing painted beyond them. (Your question here was the camera, and you picked 52 degrees.)
4. **When a place has a model, does it still need the three painted plans?** Your rule of 2026-12-17 (MAP-56) asks for them. Recommended: a new place needs a model or the plans; the plans we have stay as the fallback.
5. **A tap on a foe picks them as the target.** Recommended: the next step, together with the fight on this page (CON-123). Here a tap only tells who and how far.
6. **Is this the way to make the figures** (§6): a hidden 3D model, Blender from a script, a sheet with no colour and a palette? Recommended: yes. It answers every read of Vera's that stopped at figures looking away. The price is about $0.33 a figure instead of $0.03.
7. **The pictures' budget:** at most $3 for the first step, the Mill's nine figures, Bren first as the sample. The skins and everything else are asked for later, set by set.

## 10. PRs, tests and the exit

| PR | Carries | Tested by |
|---|---|---|
| 1 `app:` Spike | `RealityRenderer` with the living page's yard, sheets and shader behind a developer switch; the numbers of §7 | a person with the phone: Instruments on his iPhone |
| 2 `table:` The model on the wire | `model`, `hour`, `figures` in the seat contract with fixtures; the place record and the scene header read them; a decision record. A small `app:` PR follows at once with the fetched types and nothing drawn yet | tests with no model: fixtures, load refusals, a disguised creature's figure (W9) |
| 3 `studio:` The yard | the ground and figure scripts, the skins, the yard's `model`, the Mill's figures and palettes | the pack load; Zoya, W6 among the rest; Stas looks |
| 4 `app:` The geometry | `Diorama` in `Screen` | tests with no model: W1 to W5 on the recorded fights, and which side each figure shows |
| 5 `app:` The page | the model, both views, chips, the card, the four lights, the fallbacks | screenshots in light and dark; W7 on them; W8 by counting frames |
| 6 `studio:` The Mill's other four places | road, storeroom, cellar, green, and each scene's hour | the pack load; Zoya |
| 7 `studio:` The other ten places and their creatures | after v1 if question 1 is yes | the pack load; Zoya |

Lock bumps in nat20-table follow 3, 6 and 7.

**Exit.**

| Row | Lowest layer that tests it (nat20-table decision 0080) |
|---|---|
| W1 to W5 hold on the four recorded fights, and W9 on a disguised creature | a test with no model |
| W6: each face matches its portrait | a person: Zoya, then Stas, on one sheet |
| Each of the five places opens in four lights and two themes, with no missing picture | a test with no model: screenshots in CI |
| At rest no frame is made, and the phone stays as cool as on today's page | a person: Instruments, ten minutes on his iPhone |
| Vera, blind, on the side view of a melee, says who is with her, who is against her and who is down | the `vera` agent |
| Stas plays the yard and the cellar on his iPhone and once on the Mac | a person |

**Not in it:** walls and cover as rules, the fight with one caption (CON-123), moving or striking by a tap, turning the model, figures the player sees in 3D, weather.

**Owed outside this file, once accepted:** the canvas page "Who's where"; `picture-book-design.md` §7.3 and a row in its §15; `picture-book-spec.md` P2; `picture-book-system-design.md` §6.3 and its module list; task rows in nat20-table, with CON-123 and CON-85 pointing here.
