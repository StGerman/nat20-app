# Brief: Fine Print on variant 4a, the device carries the model call

- **Status:** Spike brief, Proposed. Stas picked variant 4a on 2026-11-28 (card in the thread), after the iPhone sign-in spike passed (nat20-app #4). This file replaces the one-process brief (variant 2) that was here before.
- **Reader:** an agent that starts with an empty context. Read this file first, then only what it points to.
- **Repository:** [StGerman/nat20-app](https://github.com/StGerman/nat20-app), public, MIT. The table is [StGerman/nat20-table](https://github.com/StGerman/nat20-table), public, MIT, with content under CC-BY-4.0.

The table is the program that runs a game: the rules engine, the AI Narrator (DM), the AI players and one human. It stays what it is today: TypeScript on Node plus a Rust engine process, in nat20-table. Variant 4a changes only **where the model call is made**. The table server composes every call, but the server holds no ChatGPT token. It hands each call to the human's own device. The device adds its token, calls OpenAI, and streams the answer back unchanged.

```
iPhone or Mac app (Swift)                          Table server (nat20-table, on Stas's Mac first)
 ├─ WebView: the page        ⇄  seat wire  /seat   ⇄  loop, agents, tools, guards, the engine process
 ├─ Sign in with ChatGPT, Keychain
 └─ Relay                    ⇄  relay wire /relay  ⇄  ResponsesSession → RelayTransport
      └─ HTTPS POST api.openai.com/v1/responses, with the device's own token
```

| What | Where |
|---|---|
| Rules, rolls, engine log; who sees what (Rule 3) | server (engine process) |
| Whose turn, guards, retries, tools, prompts, the agent loop | server (`game/`, unchanged except the transport) |
| The HTTPS call to OpenAI | device |
| The ChatGPT token and its refresh | device (Keychain), never anywhere else |
| The window and the page | device (SwiftUI shell over the page) |

## 1. The goal

**Spike exit.** Milestone 6's exit of *The Silent Mill*, scene 1 then scene 3 (`npm run play:exit`, about 35 minutes), played to its end, where:

1. The table server runs on Stas's Mac with **no ChatGPT token**: none on disk, none in its environment, none in its logs.
2. The **iPhone app** is the human's seat and the relay for every model call: the Narrator, the AI players, the describer and the suggester. The Mac app is not running. (Question 1 below: iPhone or Mac app for the exit.)
3. Locking the phone for a minute in the middle of a scene pauses the table. Unlocking goes on from the same call. The run does not end as `offline`.
4. The audit passes: every roll in the transcript is in the engine log (nat20-table Rule 4). There is no token in the run folder or on either wire.

**Checked without a model (CI, every PR):**

| Check | Lowest layer |
|---|---|
| `ResponsesSession` over `RelayTransport` passes AGT-149's rows against the fake Responses server through a fake device in TypeScript: `store:false`, full history, no call after `narrate` in `narrate` and `combat_over` wakes | test, no model |
| A relay that drops in the middle of a call: the call is resent once on reconnect and the turn completes. A second drop, or no relay within the wait, stops the run as `offline` | test, no model |
| 401: the device refreshes and retries once. A failed refresh reaches the server as `done 401` and stops the seat with `login`. 429 stops with `usage_limit` and its card | Swift unit test with a local fake server, and a TS test |
| The page can never get a relay message: the seat schema has no relay types, and `/relay` refuses the seat token, a browser `Origin`, and a socket that does not open with the relay `hello` | test, no model |
| No `Bearer`, token or refresh token in the run folder, the server's logs or its environment | test, no model |
| The Swift client builds for the iPhone and the Mac, and its relay and sign-in tests pass in the simulator | macOS CI job |

**Only Stas checks:** sign-in in the app on his iPhone, the exit played by him, the lock-the-phone pause, and whether it still feels like the same game.

**Later, not in the spike:** the server in the cloud; the lobby; a second human; Bonjour discovery (CON-33); signing and the DMG.

## 2. Fixed inputs

- **The table, unchanged** apart from the transport seam: `game/` in nat20-table, pinned at `8f329c8` (`main` on 2026-11-28) or later. Its own tests are the oracle. The table is not ported, so the behaviour spec and golden-replay oracle of the old brief are not needed.
- **`ResponsesSession` (AGT-149)**, our own loop with no agent framework (compared 2026-11-28: own loop, OpenAI Agents SDK, Vercel AI SDK). It takes a `ResponsesTransport` instead of calling `fetch` itself:

```ts
interface ResponsesTransport {
  /** POSTs one Responses request body; yields every SSE `data:` payload verbatim, then the status. */
  post(body: object, signal: AbortSignal): { events: AsyncIterable<string>; done: Promise<{ status: number; code?: string }> };
}
```

  Two implementations ship. `RelayTransport` sends over the relay wire. `FakeTransport` serves tests through `tests/responses/fake.mjs`. A third, `DirectTransport`, holds Stas's token on his Mac for benches and unattended all-AI runs (the `engine/siwc/spike.mjs` path). It is a developer tool and is never shipped.
- **Seat wire v1** (`game/src/seat-wire/messages.ts`) and the page (`game/src/page/`), unchanged.
- **The SwiftUI shell** (`shell/` in nat20-table, decision 0093): the page in one `WebView`, the socket in `Shared/Wire.swift`, iPhone and Mac targets, and the link pasted from `npm run play:demo -- --seat web --seat-lan`.
- **The sign-in spike** (`ios/SignInSpike/` in this repo, nat20-app #4): PKCE S256, loopback listener on `127.0.0.1:1455` inside the app, the in-app sheet as default, Keychain, refresh. Its review lists three fixes for real use: write with `SecItemUpdate` and check the status; read the listener up to the first CRLF; make `Loopback` Swift 6 safe.
- **Decisions:** 0016 (no client on the engine contract), 0080 (each exit row names its lowest test layer), 0083 (the engine rolls), 0090 and 0093 (seat wire, one SwiftUI shell), 0091 (players' own ChatGPT plan, no second provider), 0100 (the server apart from its windows). 0105 (Proposed, nat20-table) records 4a and replaces 0100's token half.
- **Rules** from nat20-table's `CLAUDE.md`, word for word: 1, 3, 4, 7, 8 and 9.

## 3. Facts of the environment

**Sign in with ChatGPT**, open-source flow (developers.openai.com/siwc, read 2026-11-21; Mac spike 2026-11-21; iPhone spike 2026-11-28):

- Authorize at `https://auth.openai.com/api/accounts/authorize` and get the token at `.../oauth/token`, with PKCE S256 and the callback to `http://127.0.0.1:1455/auth/callback`. The client is registered dynamically (`dynamic_agent_client`, the issued id starts `oaiapp_`). The access token lives 3600 s, and refresh works.
- **On the iPhone (14 Pro Max, iOS 27.2.1):** the sheet in the app signed in (45 s with the login, app in front). Safari signed in twice (15 s and 10 s, app in the background, inside the roughly 30 s iOS allows). The Keychain kept the sign-in through a cold start. Model calls took 2.5 to 3.6 s.
- Inference is `POST /v1/responses` only, with `stream: true` and `store: false`, the full history on every call, and no `previous_response_id`, `max_output_tokens`, `temperature` or hosted tools. Function tools work.
- `429 subscription_sharing_usage_limit_exceeded` means the plan's window is spent, with no fallback. `403 subscription_sharing_user_not_eligible` means the plan can't share.
- Caching depends on the model: `gpt-6.1-terra` cached 78% of a repeated prefix, `gpt-6.2-sol` 0%. The Narrator's model is terra (Stas, 2026-11-21).
- **Unchecked:** OpenAI's terms for calls that a server composes and a player's own device sends. That is fine on the player's own Mac. It must be checked before a cloud server (the hosted SIWC interest form is filed).

**iOS and macOS:**

- iOS suspends an app seconds after it leaves the screen, and its sockets go with it. `beginBackgroundTask` buys about 30 s, which is enough to finish a call already in flight (2.5 to 3.6 s) and send its `done`.
- A `WebPage` can be shown by one `WebView` at a time. Drawing it in two branches traps at launch (nat20-table, 2026-11-25).
- Plain HTTP and WebSocket to `127.0.0.1` and the home network need `NSAllowsLocalNetworking`, which the shell already sets.

**People:** Vera, the litmus persona (nat20-table `.claude/agents/vera.md`), reads every new line a player sees. The main audience is English speakers. The Narrator is «Рассказчик» in Russian.

## 4. The relay wire

The relay wire is a second WebSocket on the same listener as the seat, at path `/relay`. It has its own schema and hash in `game/src/relay-wire/messages.ts`, checked in `hello` the way the seat wire checks its own. Only the Swift relay reads it.

**The page can never open it** (Rule 3, structural; Copilot's finding on table #521). A separate path is not enough on its own, because a browser page holds the seat token in its URL (`driver.ts:296`). So:

- The relay has its own credential, a relay token apart from the seat's. The `--seat-lan` link carries both (`?token=…&relay=…`). The Swift app keeps the relay token, as it already keeps the seat token in `Shared/Wire.swift`, and never passes either to the page. A browser page's URL never has a relay token.
- `/relay` refuses the seat token, and any socket that sends an `Origin` header. Every browser WebSocket sends one; `URLSessionWebSocketTask` does not.
- A test with no model: the seat token, and a socket with a browser origin, each get refused and no `call`.

| Direction | Message | Meaning |
|---|---|---|
| device → server | `hello {wire, hash}` | A relay is here and signed in |
| device → server | `signed_out {}` | No token, or the refresh failed: the server pauses and the page asks for a sign-in |
| server → device | `call {id, body}` | POST this body as it is, adding only `Authorization` |
| device → server | `event {id, data}` | One SSE `data:` payload, verbatim |
| device → server | `done {id, status, code?}` | The HTTP status, and the error `code` when there is one. No account details |
| server → device | `cancel {id}` | Abort that call (`TurnSession.cancel`) |

Rules:

- One relay per table. A second one takes the place of the first, as a second window does on the seat wire (`CLOSE_REPLACED`).
- Calls may overlap (the suggester runs beside the others), and they are told apart by `id`.
- **Drop in the middle of a call:** the server holds the turn and waits for a relay (proposed: 15 minutes, still counted against the run's time limit). It resends every call that has no `done` and was not cancelled, with the same id and body, and drops what the first attempt streamed. A second drop on the same call, or no relay within the wait, is `offline`, as `stopsTheRun` does today (`loop.ts:288`). A per-purpose timeout counts from the latest send.
- **401** is handled on the device: refresh, retry once, then `done 401`.
- When the app is about to leave the screen, the device asks iOS for background time, finishes the calls in flight, then lets the socket go.
- The wire never carries a token, a plan name or a usage figure. Usage comes from the response's own `usage`, as it does now.

## 5. Where the code lives (Question 2)

- **Recommended: the client stays in nat20-table's `shell/`.** Sign-in and the relay are added there. nat20-app keeps the spikes (the sign-in spike and this brief) and is archived once the exit passes. One PR per wire change, and the shell's CI, UI tour and pictures keep working. Variant 4a removes the reason for the new repo, which was moving the whole table into the app.
- **Alternative: the client moves to nat20-app**, copied from `shell/` at the pin. `shell/` is then frozen and deleted after the exit. The repos are cleaner, but every seat or relay wire change becomes two PRs, and the page arrives through a cross-repo pin.

nat20-app #2 (`engine-ffi`, the engine as a library) is not needed under 4a. Close it, or keep it parked for an offline game later (Question 3).

## 6. Boundaries

**The agent decides alone:** code layout, style, test tools, the order of PRs inside one step.

**Goes to Stas first:** any line a player sees, with Vera's answer quoted: the sign-in screen in the app, «waiting for your phone», a signed-out stop, and the `LoginExpired` and `UsageLimitReached` errors that name Claude today (`errors.ts`). Also any change to what the table does, a new dependency, anything that costs money, and any change to the fork.

**Out of scope:** the cloud server, the lobby, a second human, Bonjour, signing and notarisation, scenes 2 and 4 to 6, a second provider.

**Never:** a token on the server, on either wire or in a run file; an agent framework in the loop; a roll outside the engine; the page reading `/relay`; a skipped or disabled test.

## 7. Steps

One PR per step, each with its own test with no model (decision 0080). Branches and titles follow nat20-table Rule 8 (`table:` there, `app:` here). Every PR gets a review comment, 🟢 or 🟠, and Stas merges.

| Step | PR | Test with no model | Live check (Stas) |
|---|---|---|---|
| 1 | `table:` decision 0105, variant 4a | review only | reads it |
| 2 | `table:` `ResponsesTransport` seam in AGT-149, with `FakeTransport` and `DirectTransport` | AGT-149's rows on a recorded stream | none |
| 3 | `table:` relay wire and `RelayTransport`, a fake device in tests | the relay rows of §1 | none |
| 4 | shell: sign-in from the spike, with the three fixes | the spike's tests, moved | signs in on the iPhone |
| 5 | shell: the relay | Swift tests against a local fake server | one call through the phone |
| 6 | `table:` pause and resend on a dropped relay; the player's lines for it, through Vera | drop tests | locks the phone mid-scene |
| 7 | the exit, live | audit over the run folder | plays it |

Step 2 waits on AGT-150's two Claude baseline benches, as AGT-149 says. Estimate: about six PRs after the decision, sizes S to M. Stas's time is about 1.5 hours: reviews, one exit run of about 35 minutes, and the lock test.

**Verdict.** The spike passes when step 7 passes and Stas says it plays like the table he knows. The rows that follow in nat20-table `tasks/sign-in-with-chatgpt/` (AGT-148 moves to the client, AGT-149 gains the seam, a new CON row for the relay wire, CON-20 and CON-21 rewritten) are written only after he accepts this brief and 0105.

## Open questions for Stas

1. Exit on the iPhone app (recommended: the phone without the Mac app is the reason for 4a, and the sign-in already works there) or on the Mac app (your iOS freeze)? The Swift code is shared, so the other platform is the window only.
2. Does the client stay in nat20-table's `shell/` (recommended) or move here?
3. Close nat20-app #2 (recommended) or keep it parked?
4. Is the relay's 15-minute wait right, or should a locked phone end the game sooner?

## Reads

- Lev (game designer), 2026-11-28, on the one-process brief this file replaces: 23 findings, quoted on nat20-app #1. Variant 4a drops most of them with the port: the oracle, the `Host` object and the bundle. The ones about the exit (scene 1 then scene 3) and about sleep (pause, then resend once) carry over into §1 and §4.
