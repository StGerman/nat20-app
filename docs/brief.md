# Brief: the Fine Print Mac app, client stack from a clean slate

- **Status:** Spike brief, Proposed (Stas asked for it, 2026-11-28)
- **Reader:** an agent that starts with an empty context. Read this file first, then only what it points to.
- **Repository:** [StGerman/nat20-app](https://github.com/StGerman/nat20-app), public, MIT; content taken from nat20-table stays CC-BY-4.0.
- **Scope of this repository:** macOS only. iOS work is frozen until this spike has a verdict (Stas, 2026-11-28). Everything here is built so that an iOS port later moves the same pieces, not new ones.

The table is the program that runs a game: the rules engine, the AI Narrator (DM) and AI players, and one human. Today it is TypeScript on Node plus a Rust engine process, in [StGerman/nat20-table](https://github.com/StGerman/nat20-table) (public, MIT; content CC-BY-4.0). This repository puts the whole table inside one Mac app with no process of our own beside it, so the same build can later run where spawning a process is not allowed.

---

## 1. The goal, checkable without a person

**Spike exit.** The Mac app, started by a double click in Finder on a machine with nothing else installed, does all of this:

1. Signs the player in with their own ChatGPT plan (Sign in with ChatGPT, open-source flow), keeps the token in the Keychain, refreshes it.
2. Plays Milestone 6's exit of *The Silent Mill*, scene 1 then scene 3 (`npm run play:exit`: `--scenes s1_village_green,s3_mill_yard`), to its end: the Narrator and the AI players on the player's ChatGPT plan, the human at the page. That covers party talk, a scene change with its summaries, and a fight with reactions and a goblin who may yield (`snitt_yielded`). Scene 1 alone has no fight, no scene change and no deed that comes back (Lev, 2026-11-28). About 35 minutes at the table.
3. Runs the rules engine inside the app's own process, as a library. The app starts no process of its own (`ps` shows none; WebKit's own helper processes don't count).
4. Writes the run folder: engine log, seat wire, transcript. The audit passes: every roll in the transcript is in the engine log (nat20-table Rule 4).

**Checked without a model (CI, every PR):**

| Check | Lowest layer |
|---|---|
| The engine library replays every `contract/fixtures/*.jsonl` of the pinned nat20-table through the C ABI, each response equal to the fixture's | test, no model |
| The table replays the golden seat-wire transcripts (`yard`, `green`, `the-way-back-ru`) and the page reaches the same state | test, no model |
| The loop against a fake Responses server: `store:false`, full history, no call after `narrate` in a `narrate` or `combat_over` wake, 401 refresh, 429 stop card | test, no model |
| The app bundle has no executable besides the app; launch from Finder reaches `hello` | macOS CI job |
| No token, address or plan figure in any file of the run folder or on the seat wire | test, no model |

**Evidence, not shipped:** the narration judge from Stas's tools runs over the exit run folder (nat20-table scope §6.3: no narration contradicts the engine); Lev's `trace` of the run if wanted.

**Only Stas checks:** the sign-in on his Mac with his plan, the exit played by him, and whether it still feels like the same game.

**Later, not in the spike:** scenes 2, 4, 5 and 6, road cards live, the lobby, the phone, signing and notarisation, the DMG.

## 2. Fixed inputs: use them, never rewrite them

Pin nat20-table by commit (start from `8f329c8`, `main` on 2026-11-28) and take these from it unchanged:

| Input | Where in nat20-table | How it reaches this repo |
|---|---|---|
| Engine wire: every command, event, error and view | `crates/nat20-api-contract/`, `contract/protocol.md`, `generated/` | Cargo git dependency by `rev` |
| Engine server logic: `Server::new()`, `Server::handle_line(&str) -> String` | `crates/nat20-api-server/src/lib.rs`, `server.rs` | Cargo git dependency by `rev`, wrapped in a C ABI here |
| Rules: `nat20_core` (fork StGerman/nat20, branch `demo`) | pinned in nat20-table's `Cargo.toml` | comes with the server crate; never a direct dependency |
| Conformance fixtures | `contract/fixtures/*.jsonl` (51 files) | read from the pinned checkout in tests |
| Content: scenarios, pregens, maps, worlds, registry overlay | `scenarios/`, `pregens/`, `maps/`, `worlds/`, `content/registries/` | copied into the app bundle by a pinned script; CC-BY-4.0 attribution kept |
| Prompts and primers | `game/src/agents/primer/*.md`, prompt text inside `game/src/agents/*.ts` | moved with the table code (section 4) |
| Seat wire v1 message schemas | `game/src/seat-wire/messages.ts`, `schema.ts` | moved with the table code |
| The page (React 19, reducer, design tokens) | `game/src/page/` | moved; built with Bun (`page/build.ts`) into three files; it refuses a host built from another wire by hash (`__WIRE__`), so keep that check next to the engine's |
| Mac shell lessons | `shell/Mac/` | read, not copied: see section 3 |

Decisions that bind this work (read each before touching its area): 0016 (no client on the engine contract), 0080 (each exit row names its lowest test layer), 0083 (engine rolls), 0090 and 0093 (seat wire, one SwiftUI shell over the page), 0091 (players' own ChatGPT plan, no second provider), 0098 (type: Literata, drop cap), 0100 (the table server owns token, lobby and runs; this spike may supersede its option B with in-app D).

Rules from nat20-table's `CLAUDE.md` that hold here word for word: Rule 1 (contract first), Rule 3 (visibility is structural), Rule 4 (the engine rolls), Rule 7 (content and licences), Rule 9 (dependencies).

## 3. Hard facts of the environment

**Sign in with ChatGPT** (developers.openai.com/siwc, read 2026-11-21; spike on Stas's Mac 2026-11-21):

- Open-source flow: PKCE S256, dynamic client registration (`dynamic_agent_client`, the issued id starts `oaiapp_`), authorize at `https://auth.openai.com/api/accounts/authorize`, token at `https://auth.openai.com/api/accounts/oauth/token`, callback to `http://127.0.0.1:1455/auth/callback`. The listener must be on the machine whose browser signs in.
- Access token lives 3600 s; refresh works; response carries `earliest_refresh_at`.
- Inference is `POST https://api.openai.com/v1/responses` only: `stream: true` and `store: false` required, full history every call, no `previous_response_id`, no `max_output_tokens`, `temperature` or hosted tools. Function tools work.
- Limits: `429 subscription_sharing_usage_limit_exceeded` (plan window spent, no fallback), `403 subscription_sharing_user_not_eligible` (plan can't share).
- Caching depends on the model: `gpt-6.1-terra` cached 78% of a repeated prefix, `gpt-6.2-sol` 0%. Narrator model: `gpt-6.1-terra` (Stas, 2026-11-21).
- Hosted SIWC (a server holding players' tokens) needs OpenAI partner approval. Never send a player's token anywhere but OpenAI.

**macOS and the app:**

- SwiftUI on macOS 27, Xcode 27, Apple Silicon only. A `WebPage` can be shown by one `WebView` at a time; drawing it in two branches of the view tree traps at launch (nat20-table, 2026-11-25). Keep each page's view in one place and move it.
- An app launched from Finder gets no shell `PATH` and no user environment. Paths come from the bundle.
- `nat20_core` finds its registries by `NAT20_REGISTRY_ROOT` (set it to the bundle), but its geometry root is a compile-time path (`core/src/engine/geometry.rs`, `GEOMETRY_ROOT` from `CARGO_MANIFEST_DIR`). Inside a bundle that path is wrong: it needs a fork change (an env var or a setter) under nat20-table Rule 6, as its own `core:` PR.
- `nat20_core` embeds Lua 5.4 (`mlua`, vendored C) and Rhai, and keeps a process-wide registry. One table per process.
- JavaScriptCore runs inside the app with no extra process. The loop spends nearly all its time waiting on the network, so JIT does not matter to it (and an iOS port later has no JIT in a bare `JSContext`).

**People and words:**

- Vera, the litmus persona: never used Terminal, never played D&D, quits at install steps, jargon, being told she typed it wrong, and lost progress. Any line a player sees goes through the Vera test (nat20-table `.claude/agents/vera.md`).
- The table plays in Russian or English; the main audience is English speakers. The Narrator's label is «Рассказчик» in Russian.

## 4. The seams, with exact interfaces

The port moves the table's TypeScript into a `JSContext`. Everything the code got from Node comes through one host object that Swift provides. Nothing else crosses.

```
SwiftUI app
 ├─ WKWebView: the page (React)            ⇄ seat wire v1 messages (JSON, in process, no socket)
 ├─ JSContext: the table (loop, agents)     ⇄ Host (below)
 └─ Rust staticlib: the engine              ⇄ C ABI: one request line in, one response line out
```

**Engine C ABI** (this repo, crate `engine-ffi`, over nat20-table's `Server`):

```c
typedef struct N20Engine N20Engine;
N20Engine *n20_engine_new(void);                                   // NULL if the engine failed to start
char *n20_engine_handle(N20Engine *, const char *request_line);    // one JSON line out, NULL on a panic
void n20_string_free(char *);
void n20_engine_free(N20Engine *);
```

As built: `crates/engine-ffi/include/nat20_engine.h`, Swift wrapper `swift/EngineKit`. Paths come from the `NAT20_*` environment variables (`NAT20_REGISTRY_ROOT`, `NAT20_DATA_DIR`, `NAT20_PREGENS_DIR`, `NAT20_MAPS_DIR`, `NAT20_WORLDS_DIR`), read once at first use; the app sets them to its bundle before the first engine (step 2). The lines are the engine wire exactly as `nat20-api-server` reads and writes them over stdio. `hello` returns the schema sha256; the table refuses to start on a mismatch (nat20-table Rule 2).

**Host object** (TypeScript type, implemented in Swift, faked in Node for tests):

```ts
interface Host {
  engine(line: string): string;                                   // the C ABI above
  responses(body: string, onEvent: (sse: string) => void): Promise<{ status: number }>;  // POST /v1/responses with the current token; Swift refreshes on 401 and retries once.
  // onEvent gets every SSE event, including `response.function_call_arguments.delta`: the narration preview is read from the `narrate` call's argument deltas (today `agents/preview.ts` reads the partial call).
  readText(path: string): string | undefined;                     // bundle content, read only
  appendLine(runFile: string, line: string): void;                // run folder: engine log, seat-wire.jsonl, transcript
  now(): number;                                                  // ms
  random(): number;                                               // never for a roll: the engine rolls
  log(level: "info" | "warn" | "error", line: string): void;
}
```

**Kept from nat20-table as they are:**

- `Seat` (`game/src/table/types.ts:154`): `show`, `ask`, and the optional `busy`, `preview`, `unnarrated`, `answering`, `suggest`, `takeCommands`. The page's seat is `WebSeat` without its WebSocket: messages go through `WKScriptMessageHandler` one way and `evaluateJavaScript` the other.
- `TurnSession` (`game/src/agents/sdk-session.ts:145`): `turn(message, purpose) → { text, final, usage }`, `close()`, `readonly settling?` (a timed-out turn still to come, decision 0053), `cancel?()`. The new implementation is `ResponsesSession` (nat20-table AGT-149) for every model session: the Narrator, the AI players, the describer and the suggester. Our own loop, no agent framework (compared 2026-11-28: own loop, OpenAI Agents SDK, Vercel AI SDK; own loop chosen).

**What goes:** the Claude Agent SDK, Ink and the terminal seat, Langfuse, `node:child_process`, `node:http`, every `process.exit`. Today 44 files in `game/src` import `node:` modules (`fs` 42, `path` 40, `child_process` 8, `crypto` 6, `http` 2): each becomes a `Host` call or goes.

## 5. The oracle: what the table must keep doing

Half the table's behaviour lives only in its code and its history. An agent that ports the code without this rebuilds a different game. The oracle has three parts.

**5.1 Behaviour spec (to write first, `docs/oracle/table-behaviour.md`).** Extracted from nat20-table's `game/src/table/` and its tests, one numbered line per behaviour, each with the file and test it came from. At least (Lev's read, 2026-11-28, added items 2 to 12):

1. **Who wakes when:** the Narrator's wakes and their purposes, the AI players' turns, the human's prompt, and the two other model sessions, the describer and the suggester (AGT-149).
2. **Party talk:** each AI player raises a hand; speaking to someone hands them the floor; every raised hand speaks; the Narrator is told who still waits (`table/floor.ts`; decisions 0039, 0040, 0049, 0050). Most of scene 1 is this.
3. **Engine lines wait for their narration**, and a failed narration still shows them (decision 0041, `Seat.unnarrated`, `loop.ts:2664-2716`).
4. **The human is never refused:** a numbered choice becomes a full engine command with no model call (`table/choices.ts:1-5`); typed words are never refused (`loop.ts:1292`).
5. **Scene to scene:** at a scene's end everyone writes a summary, each agent's session is dropped and started again from it, and the Narrator's `remember` facts and the players' notes are fed back (decision 0034, AGT-6, `loop.ts:788-810`, `agents/dm.ts:405-411`). With `store:false` this is the only memory across scenes.
6. **Fights:** monster turns are a scripted engine policy, never a model (decision 0015); everyone who may react is woken and the first line wins (decision 0042, `table/reactions.ts`); free text on the human's turn goes through `map_combat`; surrender (decision 0021).
7. **Numbers:** numbers are allowed; the guard refuses a number only beside a hidden statistic (decision 0064, `table/guards.ts:44-70`). Before a roll, the Narrator says what success and failure bring (Rule 4, decision 0083).
8. **The rest of the guard:** it refuses a cited roll the log lacks, an id only the DM knows, and in Russian runs a word in Latin letters (`table/guards.ts:226`, decision 0067).
9. **A wake ends at its settling tool** (decision 0053), and no call follows `narrate` in `narrate` and `combat_over` wakes (nat20-table #457, #510, AGT-149).
10. **What a seat sees** (Rule 3): own sheet, own notes, what the character perceives; never the scenario, DCs, monster HP. The situation panel is built only from the human's own view; `/options` and `/sheet` work (`table/situation.ts`, scope acceptance 6). AI players get a primer and nothing about what lies ahead (decision 0048).
11. **Retries, then the fallback and its cause:** at most 2 retries per decision (scope §6.5), counted per decision, then the fallback with a recorded cause: `retries`, `timeout`, `error`, `unmapped`, `unanswered`, `cut_after_narration` (`table/types.ts` `FallbackCause`, `state.ts:192`, `loop.ts:1626`).
12. **Stops and what they keep:** `time_limit`, `stalled`, `usage_limit`, `login`, `offline`, `operator`, `crash` (`loop.ts:288` `stopsTheRun`). To build, not in the code yet: a «Start again» card (the Mill keeps nothing; design `sign-in-with-chatgpt-system-design.md:144`) and a «plan not eligible» stop (design :107, :145). A suggestion call never stops the run (it gives up silently, `agents/suggest.ts:14`), and its share of plan usage is reported.
13. **Road cards:** two or three choices, the human votes first (decision 0062), then each AI seat. The Mill has none, so this line is proved by replaying `the-way-back-ru.seat-wire.jsonl` with no model, not live in the spike.

**5.2 Golden transcripts (exist).** In nat20-table: `game/test/fixtures/*.seat-wire.jsonl` (green, yard, the way back), `m7_*` inputs, session logs and transcripts, `seat-lines-*.txt`. Replay them with no model; the page and the engine log must come out the same. `yard.seat-wire.jsonl` (712 KB) is the golden of the exit's scene 3; `green` (17 lines) is scene 1's opening only. In StGerman/nat20-runs, the Opus run `runs/full-2026-11-21T13-39-23-446Z` is a reference read, not an exact-replay oracle: it was played on table `651ffe3`, not the pin, and its verdict (nat20-runs `a20b6ed`) is pending.

**5.3 Fake Responses server (exists).** `tests/responses/fake.mjs` in this repo (from the 2026-11-28 agent-loop comparison): refuses `store` other than false, a non-stream call, `previous_response_id` and sampling fields; 401 refresh and 429 cases are still to be written against it.

## 6. Boundaries

**The agent decides alone:** code layout inside this repo, Swift and TypeScript style, test tools, the order of PRs inside one step of section 7.

**Goes to Stas first:** any line a player sees (with the Vera test quoted), any change to what the table does (a line of 5.1 that changes), a new dependency, anything that costs money (an Apple account, a paid service), and anything that would change nat20-table or the fork.

**Lines a player sees that must change** (each goes to Stas with Vera's answer): `words.stoppedAtHost` («Ctrl+C in the terminal», `table/words.ts:499`), and the `LoginExpired` and `UsageLimitReached` errors that name Claude (`errors.ts`; design `sign-in-with-chatgpt-system-design.md:107`).

**Open, for Stas:** a sleeping Mac drops the network, and today `stopsTheRun` (`loop.ts:288`) then ends the run as `offline`, losing the Mill. Proposed: sleep pauses the table through `takeCommands` and the call in flight is retried once; closing the window never ends a game, Cmd-Q does (decision 0100). Until he decides, it is a known gap.

**Out of scope for the spike:** iOS, the lobby, a phone, Bonjour, signing and notarisation, scenes 2 to 6, the judge, benches, Langfuse, a second provider, a server of any kind, new game features.

**Never:** an agent framework in the loop; a token on the seat wire or in a run file; a roll outside the engine; a hand-written wire type (they come from the contract crate); a skipped or disabled test.

## 7. What comes out, and who runs what

One PR per step, each with its own test with no model (decision 0080). Branches `<component>/<short-description>`, PR titles `app: …`, review comment 🟢 or 🟠 as in nat20-table Rule 8. Stas merges.

| Step | PR | Test with no model | Live check (Stas) |
|---|---|---|---|
| 1 | `engine-ffi`: Rust staticlib over `Server`, C header, Swift package wrapper | all pinned contract fixtures replay through the C ABI on macOS CI | none |
| 2 | Bundle: content copied by pinned script, `NAT20_REGISTRY_ROOT`, geometry fix in the fork | `hello` from inside a Finder-launched app on CI | none |
| 3 | Oracle: `docs/oracle/table-behaviour.md` from 5.1 | review only | Stas reads it |
| 4 | Table in `JSContext`: `Host`, node-free bundle, `WebSeat` over script messages | golden seat-wire replay reaches the same page state | none |
| 5 | Sign in with ChatGPT in Swift: loopback 1455, PKCE, Keychain, refresh | self-callback with a stale and a right `state` | sign in on his Mac |
| 6 | `ResponsesSession` in the table, against the fake server | 5.3 cases | none |
| 7 | The exit live: scene 1 then scene 3 of the Mill | audit over the run folder; the judge over it as evidence | Stas plays it |

Live runs happen only on Stas's Mac; a cloud agent cannot build or run the Swift app, only its Rust and TypeScript parts. CI on macOS runners is the agent's only way to see the app.

**Verdict.** The spike passes when step 7 passes and Stas says it plays like the table he knows. Then a decision record in nat20-table supersedes 0100's option B, and the question of where the table code lives for good (here, or back in nat20-table behind `Host`) goes to Stas.

## Reads

- Lev (game designer, on Opus by Stas's call until 2026-11-30), 2026-11-28: 23 findings on §1, §2, §4, §5, §6, all applied above; his two questions (the exit, and sleep or a closed window) wait on Stas. His read is quoted in full on nat20-app #1.
