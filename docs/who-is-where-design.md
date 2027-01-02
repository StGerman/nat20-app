# Who's where as a small model of the place: the screen and how it is built

- **Status:** Proposed, 2026-12-30; rewritten on 2027-01-01 for the phase before v1, in which portrait tokens stand in for the painted figures. On 2027-01-01 Stas took the 60 degrees and the work began with the spike (§7, PR 1); §9 holds what is open. Pictures are paid for only on his word.
- **Asked by:** Stas, 2026-12-29: «может быть даже принести чуть-чуть 3D в разде "кто где"», then, on the first prototype, «изометрия заметно качественней».
- **His picks, 2027-01-01:** the figures wait («фигурки пока придержим Розалия обещала мне с ними помочь»); before v1 the work is the map itself; people on it are **tokens** («берем жетон»), under a camera closer to straight down than before («сделать ее чуть ближе к полностью вертикальной», then, of 52, 60, 66 and 72 degrees, «Да берем 60»). The token was picked from four stand-ins and, as he asked, a fifth reworked with Fable's advice (§8). The figures come right after v1 (§6).
- **His picks, 2026-12-30, that hold:** ground by the place, the Mill's yard as sparse stone («Редкий камень»); real shadows («Тени»); the time of day by the scene; a meadow around the yard («Луг»); soft light from the sky as well as the sun («Рассеянный»); mist only in the distance («Вдали»). His 52 degrees for the camera was picked with painted figures. Friend, foe and you told by the outline («Контур») is the token's rim now and the figure's outline later. Dropped: 3D miniatures, plaster, portraits on stands, marks on the base only or over the whole figure, the table with its cloth and mug, walnut, the circle of light.
- **Drawn on:** the living page, https://claude.ai/artifact/B3TcDfmf8YohErDfjJCbDP, which opens on the token beside the turned pawn, and before it the options lab, https://claude.ai/artifact/BWKnepGQ38qxiFoNpN46dz (both private to Stas). The canvas gets its page when he accepts them (§10).
- **Builds on:** `picture-book-design.md` §7.3 (today's page), decisions 43 and 68; nat20-table's place records (`docs/design/registries-and-picture-book-design.md`), its `CON-123`, and the seat wire. Checked on app `master` 69dd9f4 and table `main` d7868b6 on 2026-12-30, and the token, label and health words again on 2027-01-01 (table `main` 5a6ea32).

## 1. Summary

Today Who's where is a flat painted plan with round faces on it. It becomes a small model of the place: houses, hedges and piles stand up from the ground, a meadow runs on past the yard into the mist, and everything throws a shadow from the scene's own sun or lamps. The people keep the round faces they have today, now lying on the model's ground as tokens. One button looks at the same model from straight above.

What the page knows does not change. Positions, names, the reach ring, a heard sound and who noticed it all come from the table as they do now; the model is a picture of them. No rule of the game is added.

This is the rework that decision 43 and CON-123 wait for ("6 together with the rework of the plan that we planned before v1 closes"). Following a whole fight here with one changing caption is the step after it, on top of it, also before v1. A painted figure stands on the same spot a token does, so bringing the figures in later changes nothing in the map.

**Would Vera get through this alone?** To read it, yes. With each of the stand-ins, blind, she named every friend, every foe and the one out of the fight (§8). Three things still stopped her, and each has its answer in §3: the dashed ring has no words, "out of the fight" does not say what happened, and in a tight heap she reads the names and not the faces.

## 2. What Stas would ask of it (scope litmus)

| What he would type at the table | With this design |
|---|---|
| «Где волки?» | On the model, or named at the edge of the screen with an arrow. |
| «Этот волк ещё дерётся?» | No: his token is grey, without the red rim and the swords, and his name says he is lying there. The table does not tell the seat whether a fallen foe is dead, so the page does not say. |
| «Далеко до гоблина?» | A tap on him says his name and the feet. |
| «Я туда дойду?» | The ring on the ground, with its words on it. |
| «Где дверь мельницы?» | The mill stands there, its door in the wall and named. |
| «Могу спрятаться за поленницей?» | Not this design. The pile stands at its true height, but whether it stops a blow is Walls and cover. |
| «Бей того, что слева» by a tap | Not in this step (§9, question 5). |

Five of seven.

## 3. The screen

**The place.** The model fills the page, under the bars. A drag moves over it, a pinch goes in to three times and out until the whole place is in view. That is what answers "no black corners" (app #46): past the edge of the place the land goes on, so zooming out is allowed at last, and a foe never has to stand off the screen. North stays up; the model does not turn, because every distance and side the story tells ("north-west") would then need reading twice.

**Around the place.** Outdoors the same ground runs on past the frame: grass, the creek and the road out of the yard, hedges, rows of alders, and mist in layers between them, thicker with distance, so there is no far edge to see. Nobody walks there, and a finger cannot drag past the place itself. Indoors there is no meadow (§9, question 3). A ship's hold is the one room with something round it: the sea goes on past the hull (Stas, 2027-01-02).

**Two views.** A button above the dock names the view you will get: "From above" («Сверху») or "From the side" («Сбоку»). The camera rises or falls in 0.75 s at the design's own speed (decision 62), and under Reduce Motion the pictures cross-fade. From the side it looks down at about 60 degrees: a face lying on the ground keeps 87% of its height there, against 79% at 52, and the walls and doors that face you still show. At 66 a wall is a thin strip, and at 72 a house is only its roof. A token is the same token in both, so nobody has to be found again after the switch.

**What it opens on.** You, and everyone standing within 25 ft of you, none of them cut by the edge, and otherwise as close as the phone allows. Anyone standing who is outside the view has their name on a chip at the edge, as near to them as the page has room, with an arrow and the feet: "↖ goblins 1–4, 35 ft". A tap on the chip goes there.

**People.** A token: the portrait the app shows today, as a thick disc lying on the ground, about 3.8 ft across as now, so two who stand five feet apart never touch. The rim says the side: the accent for you, ink for your friends, the harm colour for foes, the line colour for the rest. A foe's name also carries crossed swords, so the side is never told by colour alone. Someone without a portrait keeps today's fallback, the kind's picture and then the first letter of the name; a portrait drawn later takes its place by itself. Two who stand closer than 4 ft step up to a foot apart, and the nearer one lies over the other. A token slides to its new place; the dashes that show the way it took stay as they are.

**Names.** A name stands at its own token and never over another one; "you" is placed first, and a place's name gives way to a person's.

**Who is down.** The token goes grey and loses its bright rim, and its name loses the swords but stays, which closes CON-85 here. The word after it changes. «Вне боя» made Vera ask every time whether he was killed, knocked out or had run away. Of a foe the table says only that he is `down`, so the page may say neither "dead" nor "unconscious"; it says he lies there: "wolf 2, down" («волк 2, лежит»). For you and your companions it keeps the word the app uses elsewhere, "unconscious" («без сознания»).

**Your turn.** The ring is still the feet the engine says you have left. Its words sit on a stretch of it you can see: "You can get here this turn" («Сюда дойдёшь за этот ход»), as on the painted plan. On this page the turn pill at the top steps aside while the dock says "Your turn", so the words stand on the screen once.

**A tap on a person** opens a small card at them: the name, "down" if they are, and the feet from you. VoiceOver reads the same line, and the people as a list, nearest first, as today.

**Time and light.** Four lights: morning, day, evening, night. Outdoors the sun's side and length follow the hour, the sky lights what the sun does not reach, and the ground is darker right under a wall, a hedge or a foot; the mist takes the hour's colour. At night the lamps and doors of the place light it. Indoors the light is the room's own lamps at any hour; the sea round a hold is as dark as at night, whatever the scene's hour. The dark theme shows the same model a step darker; bars and names follow the theme as everywhere. What the player must read (faces, rims, names, the ring) is never dimmed by the hour, by a shadow or by the mist.

**When something is missing** (never an empty frame, `picture-book-spec.md` E2): a place with no model shows today's painted plan with the same tokens; if the model fails to open, the painted plan stays. On the road the page is as today.

## 4. Rules (each can be checked)

Those marked V come from what stopped Vera on her blind reads (§8).

| | Rule |
|---|---|
| W1 | Everyone stands where the engine has them: a token is within one foot of the position sent, and nobody changes places with a neighbour. |
| W2 (V) | The place never hides a person. A token is always drawn whole, and what stands before it gives way, so that it does not seem to lie on top: a roof lifts off, a wall or a pile fades. |
| W3 (V) | From the side, with the recorded fights replayed, nobody standing within 25 ft of the human shows less than 40% of their face (the numbers are in §8). |
| W4 (V) | Everyone standing is either whole in the view or named on an edge chip, never both, never neither. |
| W5 (V) | Down is told three ways: a grey face, no bright rim, and the word. The word never says more than the table sent. A name never stands on another person's token. |
| W6 (V) | The token and the portrait in People are the same picture, from the side and from above. |
| W7 | The rim has at least 3:1 against the ground under it, in all four lights and both themes ([WCAG 1.4.11](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html)). |
| W8 | At rest nothing is drawn: no frame is made until a position, a size, the light or a finger changes. Grass and mist move only while somebody does. |
| W9 | The model shows nothing the seat was not sent. A token is made from the name, kind and portrait this seat already sees, so a wererat in disguise stands as the person (nat20-table Rule 3). |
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
| `around` | what the land does past the frame: meadow, wood, road, water, or nothing indoors; indoors with water past all four edges is a ship's hold | written by us, from the place's text; the grass, trees, creek and mist are drawn by our code and one shared sheet |

The file is refused at load, as today's rules refuse it, when a solid leaves the frame, stands on another anchor's point, or names an anchor that is not there. Working from measured solids also ends the painted plan's drift: in the yard the painted wheel lies about 20 ft south of its record and the trough about 3 ft west.

**In what order.** All fifteen places get a model before v1 (Stas, 2027-01-01), in the order a new player meets them. Until its turn a place keeps its painted plan. The six places with no ground yet where unwritten quests open get a model at once and no painted plan first (Stas, the same day; nat20-table MAP-104).

| | Places | |
|---|---|---|
| 1. The Mill | the yard, the road to the mill, the storeroom, the cellar, the green in Wendford | 5 |
| 2. The prologue | the outer quay, the quay gate in Saltmouth, the Halfway yard, the river road | 4 |
| 3. The other quests | Highsteads, the fairground in Saltmouth, the quarantine yard, the beast ship's hold, the Larder's gate and its ward | 6 |
| 4. With each unwritten quest | the caves under Dancers' Cape, the high pasture, the Dyke, Dancers' Cape, the caravanserai, Bald Hill | 6 |

**Money.** The painted sides for all fifteen, about 60 pictures, come to about $2 on fal, and the six new ones to about $0.80 more. The ground, the grass, the trees and the mist cost nothing: our own code draws them.

**The hour.** A world with a clock gives it: dawn is morning, morning and afternoon are day, evening is evening, night and the small hours are night. *The Silent Mill* has no clock, so its scenes always play as day, though the wrap-up ends "at nightfall". A scene may therefore state its own `hour`; which hour each Mill scene has is a writers' change, and Zoya reads it first.

**Walls and cover** and **Rooms you can enter**, both v1.0 gates with no spec yet, need the same solids to build the engine's walls. The model comes first and they read its data later; until then W10 holds.

## 6. After v1: the figures

Not in this phase. Stas put the figures on hold on 2027-01-01 and they come right after v1, with Rozalia's help; what the whole set holds, 463 figures, has [its own document](https://claude.ai/artifact/CkCsdPXu3zNAP7m28EtVhm) (in Russian). This section keeps what was learnt, so that nobody has to learn it again.

When they come, a person is a painted cut-out on a round base that stands where the token lay. Each is drawn from eight sides and shows the one that faces the nearest foe still standing, or the way they walk; whoever is down lies on the ground in a drawing of their own. From above the token stays. The outline says the side, worked out from the drawing. Anyone not painted yet stays a token, so the sets can arrive one at a time.

The player sees a flat painted cut-out («как итог должны получится плоские спрайты»). Behind it stands a mannequin nobody sees: one rigged human figure in Blender, put into every pose we need. An image model draws our person over it. The mannequin holds the body, its size and the turn, and since all ten stand on one sheet the model keeps their clothes the same, which it does not do across separate drawings. The model gives the hand, the face and the cloth, which a script cannot.

| Step | Done by | Costs on fal |
|---|---|---|
| 1. **Character Sheet**: one person alone on it, front, three quarters, side and back, arms out and legs apart like the Vitruvian man, with their gear beside them. The hand comes from our doodle, the face and clothes from their portrait | Nano Banana 3, over the mannequin | $0.07 to $0.09 |
| 2. **Stas approves it.** Nothing further is drawn before that | Stas | nothing |
| 3. The grey guide: ten cells, eight sides standing and two lying (on the back, face down). The approved face is projected onto the mannequin; skirts, shields and packs stand on it as plain volumes | Blender, from our script, without a window | nothing |
| 4. The ten figures drawn over that guide on one sheet | Nano Banana 3 | $0.07 to $0.09 |
| 5. The material map: skin, hair, cloth, leather, metal and so on, each in one flat key colour | FLUX.3 Klein, then our script mends it by the mannequin's body parts | $0.036 |
| 6. The sheet the app loads: the drawing without its colour, which way the surface faces, the distance to the edge, the material of each point | our script | nothing |
| 7. Colour: one line per material | written by us | nothing |

So a second goblin in another shirt is a line of colours and not a new drawing, and the outline is worked out from the sheet at whatever width the screen needs.

**What the first five taught.** Two goblin warriors, two goblin archers and Kit stand on the living page made this way.
- The guide's proportions are the result's. The first try at the four heroes stood on the goblins' mannequin, four heads tall, and Kit came out a child. People stand seven heads tall; goblins keep their big heads.
- A person is always alone on their Character Sheet.
- Every sheet of ten that Nano Banana 3 drew kept to its guide on the first try. The two warriors were drawn by Klein; Nano Banana's results please Stas more («нравятся сильно лучше чем Klein»), so it draws from now on and Klein only maps the materials.
- Still wrong: the archers smirk, both have his cuffs, and her cape is missing face down.

**Poses.** Standing, and two lying. No swing and no hurt pose. The standing one follows Stas's rule for the hero drawings, a figure about to act and never mid-act («это момент перед движением а не само движение», 2026-12-26). A four-legged mannequin, for the wolf and the rat, is untried; a dead wolf is to lie on its side, since Vera took the first one, paws up, for a toy.

| Considered | Why not |
|---|---|
| Goblins sculpted and painted by a script in Blender | Made and rejected: «Так это совсем не то!» |
| A 3D model of each person from one picture (Trellis 2, $0.30) | What this section proposed first. The drawing would still have to be done over it, and it buys poses we no longer want |
| Eight separate drawings | The image model moves a strap or a shield from one to the next |

**What it adds up to.** Kit cost about $0.20, everything right the first time. With retakes a figure is $0.25 to $0.42.

| Set | Figures | About |
|---|---|---|
| The Mill, still to draw: Ilsa, Bren, Torva, Osric, Bertil, Wenna, Gritch, the wolf, the giant rat | 9 | $2 to $4 |
| The other people of Wend | 58 | $15 to $24 |
| The creatures of the written quests who are not among those people | 15 | $4 to $6 |
| Made heroes: 13 peoples, he and she, 8 looks | 208 | $52 to $87 |
| The other SRD creatures of tier 1, as their quests get written | 173 | $43 to $73 |

The same model bought from Google and drawn overnight in batches should cost about 2.4 times less. That is worked out from the price pages and untried.

Zoya reads each set against the people's `look` lines. Anyone with no lying pose lies as their standing one turned on its side. Nothing of Blender goes into the app: only the finished sheets do.

## 7. How it is built

**The renderer: our own, small, in Metal.** One sun, one shadow map, six kinds of shape and one shader, drawn into a `CAMetalLayer` when we ask, on iPhone and Mac alike. This document first proposed RealityKit through [`RealityRenderer`](https://developer.apple.com/documentation/realitykit/realityrenderer), with this renderer as the fallback if the spike failed. The spike drew the living page's yard with both, and on the phone RealityKit failed two of the limits below. The price: about 600 lines that are ours to keep.

| Considered | Why not |
|---|---|
| `RealityView` or `ARView` | Draws all the time: a developer reports an empty still view at about 65% CPU, with no answer from Apple ([thread](https://developer.apple.com/forums/thread/817695)) |
| SceneKit | Soft-deprecated since iOS 26, and Apple says general fixes are unlikely ([page](https://developer.apple.com/documentation/realitykit/bringing-your-scenekit-projects-to-realitykit)) |
| RealityKit through `RealityRenderer` | It draws the same picture, but takes six times the memory allowed and opens in 0.3 to 3 seconds (the spike, below) |
| SwiftUI layers in perspective | No real shadows, which he picked |
| three.js in a web view | The app has no web view any more: it draws its own screens (nat20-table decision 0113) |

**The shaders.** Light by the hour, the shade under walls, and the mist are a few lines each in one Metal shader; the grass sways in its vertex half. Xcode compiles shaders only with its Metal Toolchain, which Stas's Mac does not have, so CI compiles them, one library for the iPhone and one for the Mac, both are committed, and CI fails when they no longer match their source. The mist is worked out from height and distance, not marched through, so it costs one sum a pixel.

**The people are not in the 3D scene.** A token, its rim, its thickness and the small shade under it are SwiftUI views laid over the picture, placed by the same camera. So are the names, the ring and the chips. The same token view serves the model and the painted plan, a moving token does not redraw the model, and type, Dynamic Type and VoiceOver stay the system's. The renderer then draws a still place, again only when the camera or the light changes.

**The spike (2027-01-01).** The living page's yard as a separate app on his iPhone 14 Pro Max, iOS 27.2.1, two runs; branch `app/con-158-yard-trial`, never merged.

| Must show | Our own | RealityKit |
|---|---|---|
| Painted colours unchanged, shadows cut to a tree's outline | yes | yes: 2 to 3 steps of 255 from ours on average, on a Mac |
| 60 frames a second while it moves | 120, worst frame 8.4 ms | 32, then 112 |
| Open within 0.5 s | 0.03 s packed, 0.2 s from the plain pictures | 3.0 s, then 0.3 s |
| No more than 60 MB over today's page | 45 MB packed, measured over the app with no yard open | 357 and 362 MB |
| No frame made at rest | none in three of four rests | none |
| Tokens stay on their spot while a finger moves the picture | not yet confirmed by a person | the same views |

- In the fourth rest our own drew 359 frames in 8 seconds. Only a finger on the picture or the view button starts that clock, so it was most likely a touch; the ten minutes of §10 settle it.
- While it moves at 120 frames a second it takes 44% of one processor core and up to 4.7 ms of the graphics chip a frame. The page asks for 60, which is all a map needs. The phone reported no heat after a minute and a half.
- Packed means ASTC, which iOS writes and the graphics chip reads as it is: 30 MB of pictures and shadow maps instead of 91. The first open of a place reads the plain pictures and packs them after; how long the packing takes on the phone was not measured, on a Mac it was about half a second.

**In the app.**
- `Sources/Screen` (pure, no Metal): `Diorama`, built from the same `Yard`: tokens, solids, light, the opening view, what gives way, edge chips, ring words, names. Every rule but W7 and W8 is tested there, with rectangles projected by the same camera.
- A new target `Sources/Diorama`: the renderer: turns that into shapes and textures, draws on demand, keeps its pictures, packed, in the existing art cache.
- `TableUI/WherePage`: picks the model or the painted plan, and draws tokens, names, chips, the ring with its words and the card over it.
- The meadow, the trees, the grass and the shaders ship inside the app.

**On the wire** (nat20-table's seat contract, additive, Rule 1 there):
- `SeatPlace.model`: ground sheet, solids, skins and lamps as art paths and feet; sent when the place changes, like the plan.
- `SeatPlace.hour`: morning, day, evening or night. `daylight` stays as it is.
- Nothing for the people: a token needs only what the seat is sent today. The figures will bring their own field after v1.

Any new field makes a new wire: the app refuses a table whose hash is not its own (`Reduce.swift`, `greeted`), and that check stays. So the app and the table move together: the app fetches the new types right after the table's PR merges (PR 2), and his iPhone and Mac get both builds at once. The fallbacks of §3 are for a table on the same wire that has no model or hour to send for this place yet.

## 8. What was checked

**Five stand-ins for the figures (2027-01-01).** All were tried on the living page and need no new pictures: the token, the portrait on a stand, a plain wooden pawn, the ink drawing on cut paper, and the pawn reworked with Fable's advice, a portrait on a turned stem. That last one was the recommendation; Stas took the token. Vera read each blind, on the same two moments. She told friend, foe and the one down apart in all five.

| | What she said |
|---|---|
| Token, picked | «Толстые круглые шашки с портретом сверху, вроде фишек настольной игры». Against it: «Вижу не шайку, а один штамп» |
| Portrait on a stand | «Убитый волк стоит торчком на подставке, только побледнел» |
| Plain pawn | «Волк это длинная спина, низкая голова, четыре лапы. Здесь ушки на кегле» |
| Ink drawing | «Выбирать перестала в куче посреди левого экрана» |
| Pawn with a portrait | The fallen one made her smile: «упал, как в шахматах». Against it: «Здесь я вижу фишку с волком, а не волка» |

Her two questions were the same every time: what the dashed ring is, and whether «вне боя» means killed, knocked out or run away. §3 answers both.

**The recorded fights, with tokens.** The four fights among the recorded games this app is tested on, 103 moments, 462 people standing within 25 ft of the human, tokens 3.9 ft across. In 457 of the 462 more than 70% of the face shows, at 52 and 60 degrees and from above alike. The other five are one wolf, five times, about 1 ft from a neighbour in the yard: 26% of his face shows, and 41% with the one-foot step.

The rest of this section was checked with the painted figures. What it says about names, chips and the ring holds for tokens too; what it says about poses waits for the figures (§6).

**Vera, blind, first mock (2026-12-30).** "Ilsa is gone, and I'd wonder whether she was dead." "'Tilt' made me think I should tilt the phone." "Why is goblin 4 half transparent on the second screen? Wolf 2 is faded because it's down. So is the goblin nearly down too?" "I have a moustache and a round, homely face standing up, and from above I'm a clean-shaven, hard-jawed stranger… This knocked me out the most." What made her smile: "the checked tablecloth under the whole yard."

**Vera, blind, second mock (same day, a fresh read).** She named every friend, every foe, the one out of the fight and the ring, but only from above: "In the first, we and the wolves are one heap."

**The recorded fights, with figures.** So I replayed the same four fights with the lab's silhouettes. It counts people hiding people; a house in the way is W2.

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
| "Two wolves at my back, and my man looks calmly off to the side"; "a group photograph with dogs" | Eight sides: everyone faces the nearest foe (§6) |
| "I want to hit a wolf, and I see no word for hitting" | Hitting stays in the dock, under "Your turn" (§9, question 5) |

**Vera, blind, the living page: two fights from the side, by day and by night (a fresh read, in Russian).** She placed everyone on both screens and said it herself: «кто свой, кто чужой, ясно». The step was not on the page yet.

| Her words | Here |
|---|---|
| «волков за моей спиной почти не видно, нашла их по подписям» | The one-foot step, on the page since: the least anyone shows went from 24% to 71% |
| «лапы кверху, как у игрушки. Убитый зверь валится на бок» | The lying pose (§6) |
| «волки рядом, а он стоит ровно, как на параде» | **Stays.** Everyone has one standing pose, by Stas's choice (§6) |
| «Кит повёрнут ко мне, меч у моего плеча. Первая мысль: он нападает на меня» | **Open.** He faces the goblin beyond you. When a friend stands on the line to the foe, the figure turns one side off it; to be seen on the page before the figures are built |
| «гоблин 2 натянул лук почти мне в грудь» | The engine put him there; the model only shows it (W1) |
| The dashed line: «докуда я могу дойти. Или докуда бьют. Нигде не сказано» | The ring's own words (§3), which the page does not have yet |

**References (Nina).** Nothing she found picks a view for us. Apple asks for game text and controls that stay readable at every size ([Designing for games](https://developer.apple.com/design/human-interface-guidelines/designing-for-games)); an article on visual confusion advises figures that differ from the ground in lightness, on a quiet pattern ([Game Developer](https://gamedeveloper.com/design/how-to-reduce-visual-confusion-in-your-game)); two shipped games stand painted cut-outs in a lit 3D world ([Castlebound](https://www.creativebloq.com/features/castlebound-devs-explain-a-unique-unity-technique-behind-its-paper-mario-like-visuals), [Graveyard Keeper](https://www.gamedeveloper.com/programming/graveyard-keeper-how-the-graphics-effects-are-made)).

**Not checked.** The mocks are web pages at a phone's size. On his iPhone only the yard has run (§7), one place, for a minute and a half at a time.

## 9. Choices for Stas

1. **Which places get a model before v1?** All fifteen, in the order of §5, and the six new quest places at once (Stas, 2027-01-01).

The other four are open and go as recommended unless he says otherwise.

2. **Which view does a fight open on?** From the side, as you picked, and the page remembers your last choice.
3. **What lies around a room?** A cellar has no meadow. The same soft mist, in the colour of that room's own dark, with the walls standing in it; nothing painted beyond them.
4. **When a place has a model, does it still need the three painted plans?** Your rule of 2026-12-17 (MAP-56) asks for them. A new place needs a model or the plans; the plans we have stay as the fallback.
5. **Does a tap on a foe pick them as the target?** That is the next step, together with the fight on this page (CON-123). Here a tap only tells who and how far.

The money for pictures is asked separately, outside this document.

## 10. PRs, tests and the exit

| PR | Carries | Tested by |
|---|---|---|
| 1 Spike | done 2027-01-01: the yard in both renderers as a separate app, never merged; the numbers of §7 | his iPhone |
| 2 `table:` The model on the wire | `model` and `hour` in the seat contract with fixtures; the place record and the scene header read them; a decision record. A small `app:` PR follows at once with the fetched types and nothing drawn yet | tests with no model: fixtures, load refusals |
| 3 `studio:` The yard | the ground script, the skins, the yard's `model` | the pack load; Zoya; Stas looks |
| 4 `app:` The geometry | `Diorama` in `Screen` | tests with no model: W1 to W5 on the recorded fights |
| 5 `app:` The page | the renderer, the model, both views, tokens on both, chips, the card, the ring's words, the four lights, the fallbacks | screenshots in light and dark; W7 on them; W8 by counting frames; a disguised creature's token (W9) |
| 6 `studio:` The Mill's other four places | road, storeroom, cellar, green, and each scene's hour | the pack load; Zoya |
| 7 `studio:` The prologue's four | once its pack is in | the pack load; Zoya |
| 8 `studio:` The other six | | the pack load; Zoya |
| With each unwritten quest, `studio:` | its new place as a model | the pack load; Zoya |

Lock bumps in nat20-table follow 3, 6, 7 and 8.

**Exit.**

| Row | Lowest layer that tests it (nat20-table decision 0080) |
|---|---|
| W1 to W5 hold on the four recorded fights, and W9 on a disguised creature | a test with no model |
| Each place with a model opens in four lights and two themes, with no missing picture | a test with no model: screenshots in CI |
| At rest no frame is made, and the phone stays as cool as on today's page | a person: Instruments, ten minutes on his iPhone |
| Vera, blind, on the side view of a melee, says who is with her, who is against her and who is down | the `vera` agent |
| Stas plays the yard and the cellar on his iPhone and once on the Mac | a person |

**Not in it:** walls and cover as rules, the fight with one caption (CON-123), moving or striking by a tap, turning the model, painted figures (§6), weather.

**Owed outside this file, once accepted:** the canvas page "Who's where"; `picture-book-design.md` §7.3 and a row in its §15; `picture-book-spec.md` P2; `picture-book-system-design.md` §6.3 and its module list; task rows in nat20-table, with CON-123 and CON-85 pointing here.
