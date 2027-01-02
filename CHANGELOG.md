# Changelog

Fine Print, the iPhone app. Semver, 0.x until v1; how and when a version changes is in `CLAUDE.md`.
Each release lists the PRs merged since the one before. Settings, Version, shows `0.X.Y (build)`, where
the build is the commit count of the build's commit.

## 0.5.0 (2027-01-02)

In the cloud, with no Mac:

- Signing in with ChatGPT also signs you up, New story asks who you play and which story, and your stories wait there until you come back (#198)
- The app gets a table it can talk to, also after the cloud has moved on (#205)
- The table is found on a mobile network whose name server stays silent (#209, #216)
- New story keeps what is picked while its story opens (#211), the app asks again for a story whose answer was lost (#213), and says in under a minute that nothing gets through (#215)

At the table:

- Your stories, the page a player comes back to (#183), says when one is opening, did not open or only stopped (#186)
- Who's where is drawn by our own renderer (#195), shows a place as a model (#201, #202, #204, #206 to #208), keeps a fallen foe's name and face (#214), and shows an illusion and who noticed it (#181)
- The title page follows a game that goes on to the next adventure (#193)
- Choose who tells the story and how long the companions think (#176)
- The die is thrown for every roll of the hero's (#173), turns on the dock's glass (#163) and tears off the dock (#196)
- Sounds: a few notes of double bass open a chapter (#170, #197), and the Narrator's pen scratches once it is turned on (#171)
- Every button answers a finger (#160), five vibrations have one switch (#166), and the hero's health drains and fills instead of jumping (#162)
- The arrivals book strikes, waits and signs by hand (#165)
- Things tell what happened (#168), a move says what is left of the pool it spends (#158), and a strike's line says that the foe lies unconscious (#194)
- "End turn" lights up when the dock has nothing left (#164)
- The page stays where the reader left it (#151), and his own words bring it back (#152)
- A roll's sheet in a Russian game has no English line (#174)
- The developer's screen says why a table was not reached (#155)

Fine Print Table, the Mac's menu bar:

- The code for a table reached from any network is as coarse as a home one (#154)

Under the hood:

- A script sends a build to TestFlight (#199), and the build brings the sounds from their private repository (#184)
- Goldens and the phone's library from nat20-table (#156, #157, #169, #175, #178, #180, #182, #185, #187 to #190, #192, #200)
- CI builds the iPhone app in Release (#136) and starts its simulator once (#148); UI tests wait for a slow machine (#116, #144); a clean Codex review opens the gate for docs (#153)
- Designs: small answers to the player's hand (#159), sounds and things (#161), the model of Who's where (#191, #212), and lines for it and for the ChatGPT model (#177, #179)

## 0.4.0 (2026-12-27)

At the table:

- The agents on the phone outlive a killed app: they go on from where they were (#145)
- A lost table says whether it is open at home only, and that the game goes on by itself (#146)
- The sheet and the moves say what each power does (#133)
- The developer's screen says how fast the table answered (#149)

Fine Print Table, the Mac's menu bar:

- The whole hero stands in the middle of the table's code (#142)

Under the hood:

- Goldens from nat20-table: the book offers twelve trades (#141)
- UI tests wait for a slow machine (#140, #143), and CI's simulator runs only what they need (#147)
- The design docs give the suggested moves 15 seconds to come (#139)

## 0.3.0 (2026-12-26)

At the table:

- A table from any network, when the server runs with `--remote`; the AI players and the Narrator think on the phone (#132)
- Three suggested moves in the dock, and bars while they are late (#129)
- Credits show the licences of the phone's library (#134)

Fine Print Table, the Mac's menu bar:

- The table's code is round, with your hero in the middle (#130)

Under the hood:

- What the phone library calls back is public, so a Release build keeps it (#137)
- Goldens from nat20-table (#131, #135)

## 0.2.0 (2026-12-26)

At the table:

- The hero's portrait beside the empty field, and the health line only when it matters (#127)
- The app's own notices are in the table's language (#125)
- Every face in the story is one size, so all lines start at one edge (#118)
- The send arrow stands inside the field (#121)
- One field and one draft for the dock and the arrivals book (#124)
- The story is written out word by word at the reader's speed (#111)
- The page waits for the reader (#105)
- The player's own words stand at the right (#108)
- A fight waits for the reader (#103), and the stop before it names only foes the table has shown (#109)
- A new line never pulls down a player who is reading above (#100)
- The story and the dock show who is thinking (#94)
- The hero's health is the dock's first line (#93)
- The bag on the sheet: things open, their buttons speak, Give asks whom (#98)
- Go asks what for, then where (#89)
- Who's where reads in a fight and in a small room (#85)
- The Narrator's last words stay on their page (#84)
- A fight line aimed at a thing shows the thing's name (#80)
- The storyteller's voice is chosen in Settings (#67)
- The dock keeps no empty gap over the field, and a page's dot sits on its mark (#68)

The arrivals book:

- The arrivals book is its own page, and level-up names its options (#70)
- The book's answers stand in the scene's dock (#71)
- The book is a bare page: no printed labels, every answer written whole (#73)
- The made hero's doodle on the signed title page (#83)

Fine Print Table, the Mac's menu bar:

- The window, the code, Claude's tools (#75, #76)
- The menu opens a live game in Russian too (#81)
- Say "Stop it" when the menu restarts a server started outside it (#82)

Under the hood:

- The app shows the project's version, not 1.0 (#96)
- A model call names its session (#104)
- Credits name nat20-studio's CC BY-NC 4.0 for the adventure content (#78)
- UI tests that the simulator let down run again (#87, #110, #113)
- Goldens from nat20-table (#66, #79, #88, #92, #97, #114, #115, #117, #126)
- Designs (#72, #86, #90, #102, #107, #112, #119, #120, #122, #123) and review guidance (#91, #99, #101, #106)

## 0.1.0 (2026-12-16)

Everything up to and including this file's PR: sign in with ChatGPT, the table's link from the QR
code, the native table (story, who's where, the map, people, the dock), the relay that carries the
table's model calls, Settings and Developer. From this PR on, the build number and the commit are
stamped into every build.
