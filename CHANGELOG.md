# Changelog

Fine Print, the iPhone app. Semver, 0.x until v1; how and when a version changes is in `CLAUDE.md`.
Each release lists the PRs merged since the one before. Settings, Version, shows `0.X.Y (build)`, where
the build is the commit count of the build's commit.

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
