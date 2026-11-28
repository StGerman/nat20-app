# System design: Fine Print on variant 4a

- **Status:** Proposed, 2026-11-28. Written at Stas's ask («Пиши полный system design и начинай работать над 4a»), from `docs/brief.md` (which stays the goal and the boundaries) and decision 0105 in nat20-table. Where the two differ, the brief wins and this file gets fixed.
- **Inputs fixed by Stas on 2026-11-28:** variant 4a, the whole of it; every agent on `gpt-6.1-terra`, the model mix later; structured lint for Swift, with limits on file length and argument count, as clippy has them for Rust.
- **Rows:** AGT-149, CON-34, AGT-148, CON-35, CON-36, CON-37 in nat20-table `tasks/sign-in-with-chatgpt/`. This file adds no row; §9 lists the notes the rows gain when their PRs land.

## 1. Summary

The table stays in nat20-table, on Node, with its engine process and its tests. What changes is where a model call is made. The server composes every call in a new loop of our own (`ResponsesSession`), and hands the request body to the human's iPhone over a second WebSocket (`/relay`). The phone adds its own ChatGPT token, POSTs to `/v1/responses`, and streams each SSE payload back unchanged. The phone also shows the page, which the table server now serves on the home network, so the page and the server always come from one build.

```
iPhone: Fine Print (nat20-app, Swift)              Stas's Mac: table server (nat20-table, Node)
 ├─ WebView ── GET  http://<mac>:<port>/index.html ──┐
 │            ws   /?token=<seat>  (seat wire v1) ───┤  one listener, one port
 ├─ Relay ─── ws   /relay?relay=<relay> (relay wire) ┘
 │             │                                      loop → agents → ResponsesSession → RelayTransport
 │             └─ HTTPS POST api.openai.com/v1/responses  (Authorization: the phone's token)
 └─ SignIn: PKCE, loopback 127.0.0.1:1455, Keychain, refresh
```

Nothing of the rules moves. The engine rolls (Rule 4), `projection.rs` makes the views (Rule 3), and the guards and retries of `game/` are the same code.

## 2. What changes and what does not

| Part | Change |
|---|---|
| `game/src/agents/sdk-session.ts` (`AgentSession`, `TurnSession`) | Unchanged. `AgentSession` stays as the Claude loop: the narration judge, the AGT-150 Claude benches, and any run that asks for it. |
| `game/src/agents/responses/` | New: `ResponsesSession` (implements `TurnSession`), the transports, the stream reader. |
| `dm.ts`, `player.ts`, `describe.ts`, `suggest.ts` | One line each: the `open` factory comes from the run's loop setting instead of `new AgentSession`. |
| `game/src/play/settings.ts`, `game/profiles/` | A `loop` setting (`claude` or `responses`), a `transport` setting (`relay` or `direct`), terra in the price table, and a `phone` profile. |
| `game/src/relay-wire/` | New: messages, schema hash, `RelayHub`. |
| `game/src/play/listener.ts` | New: one HTTP server per run that serves the page and routes the two WebSockets by path. `WebSeat` takes a `noServer` socket from it. |
| `game/src/page/main.ts` | One line: the socket's host is the page's own host, so a page loaded from the Mac's LAN address connects back to it. |
| Seat wire v1 | Unchanged. |
| nat20-app | New app `ios/FinePrint/` and package `Packages/TableKit/`. The spike stays until the app replaces it (§5.6). |

## 3. The decision this design takes on the gate

AGT-149 says it lands only after AGT-150's two Claude benches are recorded, because it *replaced* `AgentSession`. In this design it does not replace it: `ResponsesSession` sits beside `AgentSession`, chosen per run by `loop`. The Claude loop and its benches stay possible at any time, so the gate stops blocking AGT-149, and `play:demo`, `play:exit` and the benches keep running on Claude until Stas moves them. The `phone` profile runs on `responses` with terra everywhere (Stas, 2026-11-28). The AGT-150 terra bench and the model mix stay where they are, later.

## 4. The table server (nat20-table)

### 4.1 `ResponsesSession` (AGT-149)

Files, each under 300 lines:

```
game/src/agents/responses/
  session.ts      ResponsesSession: TurnSession; the loop of one turn
  request.ts      the request body: model, instructions, input, tools, reasoning
  stream.ts       SSE payloads → output items, partial tool input, usage, error
  tools.ts        SeatTool → function tool (z.toJSONSchema); runs a call through the seat's handler
  transport.ts    ResponsesTransport, RESTART, FakeTransport
  direct.ts       DirectTransport (developer only)
  errors.ts       status + code → the table's errors
```

**The request.** Every call is

```json
{ "model": "gpt-6.1-terra", "instructions": "<system prompt>", "input": [<the whole history>],
  "tools": [<function tools>], "tool_choice": "auto", "parallel_tool_calls": true,
  "reasoning": { "effort": "<from the run>" }, "include": ["reasoning.encrypted_content"],
  "stream": true, "store": false }
```

and never `previous_response_id`, `max_output_tokens`, `temperature`, `top_p` or hosted tools (brief §3; the fake server refuses each). With `store: false`, a reasoning item can only go back into the next call's history with its encrypted content, so the session asks for it with `include` and keeps reasoning items in the history as they came. The effort maps from the table's names: `low` → `low`, `medium` → `medium`, `high` and `max` → `high`.

**Tools.** A `SeatTool` is the Agent SDK's tool definition: a name, a description, a zod shape and a handler. `tools.ts` turns each into `{type: "function", name, description, parameters: z.toJSONSchema(z.object(shape)), strict: false}` (zod 4.6, already used for the seat wire's hash), and runs a call by parsing its `arguments` with the same zod object and calling the handler. A refused parse becomes a tool error the model reads, as the SDK does today. The model sees the bare tool names (`narrate`, not `mcp__table__narrate`); the one prompt line that names an `mcp__table__` tool is changed to the bare name for both loops.

**The loop of one turn.**

1. Push the wake message as a user item. Send the request.
2. Read the stream (`stream.ts`) into output items. Tell `onPartial` each `response.function_call_arguments.delta`, joined per item, as the SDK's partial messages do now.
3. On `response.completed`: append its output items to the history and add its `usage` to the turn's record.
4. Run every `function_call` of the response, in order, through `tools.ts`, and append each `function_call_output`.
5. If a call's tool is in the purpose's `settleOn` and succeeded (`_meta.settles_as` counts), the turn resolves for the caller now.
6. In the Narrator's `narrate` and `combat_over` wakes, a settling `narrate` also ends the loop: no further call is made, and the tool result stays in the history (AGT-137). Otherwise, if the response had function calls, go to 1 without a new user item. A response with no function calls ends the turn; its text is the turn's `final`.

**What it keeps from `AgentSession`.** The `TurnSession` shape, `settling`, `cancel()` (an `AbortController` per turn whose signal goes to the transport), per-purpose timeouts (counted from the latest send, CON-36), `TurnResult.text` and `.final`, the usage record per turn (`cache_read_tokens` from `usage.input_tokens_details.cached_tokens`, `cache_write_tokens` 0, `api_calls` per response), the phase timeline and the turn tracer. Craft as skills (`--craft skills`) has no equivalent and is refused at the start of a `responses` run; the default, `prompt`, is what runs.

**Errors** (`errors.ts`), from the transport's `done`:

| `done` | What the session does |
|---|---|
| 200 | the turn goes on |
| 401 | `LoginExpired`: the device already refreshed and retried once (§5.3), so this is a stop with `login` |
| 429 `subscription_sharing_usage_limit_exceeded` | `UsageLimitReached`: stop with `usage_limit` |
| 403 `subscription_sharing_user_not_eligible` | `PlanNotEligible` (new): stop |
| 400 | a bug of ours: the turn fails, with the body's error message in the trace |
| 5xx, or a network error on the device (`status: 0`) | resend up to 3 times, 1 s, 4 s, 16 s, then `ModelOffline` |

A dropped relay is none of these: the transport waits (§4.3), and the session never sees it except as `RESTART`.

The texts of `LoginExpired` and `UsageLimitReached` name Claude and a terminal today. Their ChatGPT wording, and `PlanNotEligible`'s, are lines a player sees: they go through Vera to Stas before the PR leaves draft (brief §6).

### 4.2 Transports

```ts
/** Marks that what the call streamed so far is void: the session drops its partial response and reads on. */
export const RESTART: unique symbol;

export interface ResponsesTransport {
  /** POSTs one request body; yields every SSE `data:` payload verbatim, or RESTART; then the status. */
  post(body: object, signal: AbortSignal): {
    events: AsyncIterable<string | typeof RESTART>;
    done: Promise<{ status: number; code?: string }>;
  };
}
```

`RESTART` is the one addition to the brief's interface. A relay that drops mid-call resends the same body under the same id (§4.3); the session must then forget the partial output items and the partial previews of the first attempt. Yielding a marker keeps that rule in the transport that knows about attempts, and the session's reader only learns to reset.

- **`FakeTransport`** plays recorded SSE payloads from a file or a function of the request, and records every body, so a test can check `store: false`, the full history, and that no call follows a settling `narrate`. A second test runs the same rows over HTTP against nat20-app's `tests/responses/fake.mjs`, copied into `game/test/fixtures/`, which refuses what SIWC refuses.
- **`DirectTransport`** POSTs with a token from a file on Stas's Mac (`NAT20_CHATGPT_AUTH`, the JSON the Mac sign-in spike wrote), refreshing it when it is near expiry. It is for benches and all-AI runs. It is never the default, refuses to start when `--seat-lan` is on (the phone is the relay then), and its file path, never its content, is the only thing a run records.
- **`RelayTransport`** hands the body to `RelayHub` (§4.3).

### 4.3 The relay wire and `RelayHub` (CON-34, CON-36)

`game/src/relay-wire/messages.ts` holds the zod schemas, `schema.ts` their hash, the same way as the seat wire (`WIRE_VERSION`, `WIRE_HASH`). The messages are the brief's §4 table: `hello {wire, hash}`, `signed_out {}`, `event {id, data}` and `done {id, status, code?}` from the device; `call {id, body}` and `cancel {id}` from the server. The server also sends `welcome {}` after a good `hello`, so the device knows the server took it before it counts itself connected.

`RelayHub` owns the relay socket and the calls:

```
calls: Map<id, { body, attempt, sink, cancelled, settled }>     ids "c1", "c2", … per run
socket: the one open relay, or none
```

- **`call(body, signal)`**: new id, store it, send `call` if a relay is up. The returned `events` is the sink; `done` resolves on the device's `done`.
- **`event` / `done`** for an unknown or settled id are dropped.
- **`cancel`** (the signal aborts): mark it cancelled, send `cancel {id}` if a relay is up, settle the sink. A cancelled call is never resent.
- **The relay drops:** nothing settles, nothing fails, no timer runs out on it. The seat's busy line says the table waits for the phone (a line for Vera). `stopsTheRun` never sees `offline` from a drop (CON-36).
- **A relay connects and says a good `hello`:** every call that is neither settled nor cancelled gets `attempt + 1`, its sink yields `RESTART`, and its `call` is sent again with the same id and body. Events of an older attempt cannot arrive, since they came over the old socket.
- **A second relay** replaces the first, which is closed with `CLOSE_REPLACED`, as on the seat wire.
- **`signed_out`**: the hub keeps its calls and sends nothing until a new `hello`; the seat's busy line asks to sign in on the phone.
- The per-purpose timeout of a turn counts from the latest send of its current call, so a phone locked for an hour is not a timeout when it comes back.

**Who may open `/relay`** (Rule 3, structural):

- the relay token, 128 random bits, apart from the seat token, compared with `timingSafeEqual`;
- no `Origin` header at all (every browser WebSocket sends one; `URLSessionWebSocketTask` does not);
- the first message, within 5 s, is a `hello` with the right wire and hash. Anything else closes with a code and gets no `call`.

The seat token on `/relay`, a browser origin, a wrong hash and a silent socket each have a test that shows no `call` reaches them.

### 4.4 One listener, the page on the home network (CON-34)

`game/src/play/listener.ts` starts one `http.Server` per run on `127.0.0.1`, or `0.0.0.0` with `--seat-lan`:

| Request | Answer |
|---|---|
| `GET /…` | the built page from `game/dist/page`, as `servePage()` does now (it moves here) |
| upgrade `/` | the seat wire, to `WebSeat` (`noServer`), token and origin checked as now |
| upgrade `/relay` | the relay wire, to `RelayHub`, checked as in §4.3 |
| anything else | 404, or the socket destroyed |

The seat's allowed origins become the listener's own origins (`http://127.0.0.1:<port>` and `http://<lan address>:<port>` for each address), so the page the app loaded from the Mac may open the seat wire and nothing else may. `main.ts` connects to `ws://${location.hostname}:${port}` when the page came over HTTP and to `127.0.0.1` otherwise, so the browser seat works as before.

With `--seat-lan` the run prints one link per address and copies the first to the clipboard (`pbcopy`), so Universal Clipboard pastes it on the phone:

```
fineprint://table?host=192.168.1.5&port=51234&token=<seat>&relay=<relay>
```

The app takes the link from a paste or from opening it. The page's URL the app loads carries only the seat token (`/index.html?port=51234&token=<seat>`); the relay token stays in Swift.

### 4.5 Running it

```
npm run play:phone          # = full.ts --profile phone: --seat web --seat-lan, loop responses, transport relay, all models gpt-6.1-terra, lang ru
npm run play:phone -- --scenes s1_village_green,s3_mill_yard      # the exit, CON-37
```

Terra goes into the price table with a price of 0 per token (the plan pays, decision 0091), so the model check passes and usage is still recorded. The run's `run.json` records the loop and the transport, never a token. A preflight for `responses` checks only that the page is built; there is no sign-in on the server.

### 4.6 No token on the server (scope §4 rows 15, 16)

One test scans a run folder, the server's stdout and stderr, and `process.env` after a `play:phone` run against a fake device whose token is a known marker: none of the marker, `Bearer`, `refresh_token` or a JWT-shaped string may appear. The relay schema has no field that could carry one, and the device never sends headers.

## 5. The client (nat20-app)

### 5.1 Layout

```
Packages/TableKit/                 Swift package, Swift 6 language mode, strict concurrency
  Sources/SignIn/                  PKCE, authorize URL, token exchange, refresh, Keychain store, loopback listener
  Sources/Relay/                   relay wire codec, RelayClient (socket + calls), SSE reader, CallRunner
  Sources/TableLink/               parse and validate a fineprint:// link
  Tests/…                          one test target per module, against local fake servers
ios/FinePrint/                     the iPhone app (xcodegen project.yml), SwiftUI
  App/FinePrintApp.swift           scenes, scenePhase → relay background handling
  App/ConnectScreen.swift          paste or open a link; remembers the last one
  App/SignInScreen.swift           the sign-in sheet
  App/TableScreen.swift            one WebView with the page; the relay's state in one line
```

Logic lives in the package, so `swift test` runs it on macOS in seconds and the Mac target (CON-39) reuses it; the app target is views and wiring. Nothing is copied from nat20-table's `shell/`; its lessons are kept: one `WebView` per page, and the page reconnects and resumes on its own (`main.ts` already does, every second, with `resume`).

### 5.2 Sign-in (AGT-148)

From the spike, with the three fixes its review asked for: Keychain writes use `SecItemUpdate`, falling back to `SecItemAdd`, with each status checked; the loopback listener reads the request up to the first CRLF; `Loopback` is Swift 6 safe (an actor around the listener, sendable callbacks). The access token is refreshed when it has less than 5 minutes left, and on a 401. A refused refresh clears the refresh token and shows the sign-in again; a refresh with no answer keeps it for the next try. Sign-out clears the refresh token on the device and keeps the host id (the flow has no revoke endpoint we have checked).

### 5.3 The relay (CON-35)

`RelayClient` opens `ws://<host>:<port>/relay?relay=<relay>` with `URLSessionWebSocketTask` (no `Origin`), sends `hello`, waits for `welcome`, and reconnects with backoff (1, 2, 4, then every 5 s) while the app is in front. For each `call` a `CallRunner` task:

1. POSTs the body unchanged to `https://api.openai.com/v1/responses` with `Authorization: Bearer <token>` and `Accept: text/event-stream`, using `URLSession.bytes(for:)`;
2. reads lines, and for each SSE `data:` payload sends `event {id, data}` verbatim;
3. sends `done {id, status, code}`, the code read from the error body's `error.code` when the status is not 200.

A 401 refreshes once and retries the POST before anything was streamed; a second 401, or a failed refresh, sends `done 401` and `signed_out`. A `cancel {id}` cancels that task, and nothing more is sent for it. A network error sends `done {status: 0}`.

When the scene goes to the background, the client asks iOS for background time (`beginBackgroundTask`), lets the calls in flight finish and send their `done`, then closes the socket. A call that does not finish in time is resent by the server when the app is back (§4.3). Back in front, the client reconnects and says `hello`.

### 5.4 The page

`TableScreen` shows the page with SwiftUI's `WebView` (iOS 26) from `http://<host>:<port>/index.html?port=<port>&token=<seat>`. The Info.plist has `NSAllowsLocalNetworking` and a `NSLocalNetworkUsageDescription` (a line for Vera). Above the page, one line shows the relay's state only when it is not ready: «Жду телефон» belongs to the Mac's page; here it is «Нет связи со столом» or «Войдите в ChatGPT». Those words go through Vera.

### 5.5 Lint and format (Stas, 2026-11-28)

SwiftLint plays clippy's part and `swift-format` plays rustfmt's:

- **SwiftLint 0.65.1** (MIT), run with `--strict`, so every warning fails, as `clippy -- -D warnings` does. CI downloads the pinned release and checks its sha256; on the Mac, `brew install swiftlint`.
- `.swiftlint.yml` limits, as Stas set them on 2026-11-28 (clippy's `too_many_arguments` is 7 and `too_many_lines` 100; ours are tighter for Swift): a file of 300 lines (comment-only lines not counted), a function body of 40 lines, 5 parameters. The other limits, the opt-in rules and the CI job (`.github/workflows/ci.yml`: `swift-lint`, `swift-test`, and `ci-ok`, the one required check) are the lint thread's, in nat20-app #6 and its `docs/quality-gates.md`, which this file does not repeat.
- Tests: Swift Testing only (`@Test`, `#expect`), no XCTest. `ci/test.sh` runs `swift test -Xswiftc -warnings-as-errors` in every package under `Packages/`, so the client builds with no warnings.
- The app's device build and simulator run join `ci-ok`'s `needs:` when the app lands (PR 4).

### 5.6 The spike

`ios/SignInSpike/` stays until the relay client (PR 7) has taken what its `Responses.swift` learned about the stream; it is removed in that PR, with its workflow. Its sign-in tests already live on, rewritten in Swift Testing, in `Packages/TableKit/Tests/SignInTests/`.

## 6. Tests, each at its lowest layer (decision 0080)

| What | Where | Layer |
|---|---|---|
| request body: `store: false`, `stream: true`, full history, `include`, no forbidden keys | `responses/request.test.ts` | unit |
| AGT-149's rows: the scripted scene from a recorded stream shows the same lines as before; no call after a settling `narrate` in `narrate` and `combat_over`; other wakes call on | `responses/session.test.ts` over `FakeTransport`, and once over `fake.mjs` | test, no model |
| errors: 401, 429, 403 become their stops; 5xx resends 3 times | `responses/errors.test.ts` | test, no model |
| AGT-149's rows over `RelayTransport` and a fake device in TypeScript | `relay-wire/relay.test.ts` | test, no model |
| `/relay` refuses the seat token, a browser origin, a wrong hash, a silent socket: no `call` | `relay-wire/guard.test.ts` | test, no model |
| drop mid-call: waits with no limit, `RESTART`, resent with the same id and body, the turn completes; cancelled is not resent; no `offline` | `relay-wire/drop.test.ts` | test, no model |
| no token in the run folder, logs or environment | `play/no-token.test.ts` | test, no model |
| the listener serves the page and routes by path; the browser seat still works | `play/listener.test.ts`, the page tests | test, no model |
| sign-in: PKCE, exchange, refresh with rotation, `invalid_grant`, Keychain update | `SignInTests` | Swift unit, local fake auth server |
| relay client: call, verbatim stream, 401 refresh and retry, 429, cancel, reconnect and `hello` | `RelayTests` | Swift unit, local fake relay and fake Responses server |
| link parsing | `TableLinkTests` | Swift unit |
| the app builds for the iPhone; lint clean | `ios.yml`, `swift-lint` | macOS CI |
| sign-in on the phone, one call through it, the lock pause, the exit | Stas | a person |

## 7. Failure and security

- **The token** lives in the phone's Keychain and in the phone's memory during a call. It is never in a wire message, a URL, the page, the server or a log. The relay schema cannot hold it, and §4.6 tests it.
- **The LAN** is plain HTTP and WS: anyone on the Wi-Fi who sees the link can take the seat, as today, and can open the relay, which gives them the request bodies (the Narrator's prompts carry hidden scene data, decision 0105's accepted cost) but never the token, since the device holds it. The link is printed and copied on the Mac only.
- **The page** cannot reach `/relay`: it never has the relay token, and its socket sends an `Origin`.
- **A phone locked for long** keeps the Mac waiting; the Mac stays awake (`keepAwake`); the game ends only by `quit`, the server stopping, or `--time-limit-min`.
- **Two relays** (the phone and a second phone): the latest wins.
- **Terra quality** is unmeasured against Claude until AGT-150. The `phone` profile is the only run on terra until Stas moves another.

## 8. Order, PRs and time

| # | PR | Size | Stas |
|---|---|---|---|
| 1 | `app:` this design | S | reads it |
| 2 | `app:` SwiftLint and swift-format, CI job | S | none |
| 3 | `table:` listener, page on the home network, `fineprint://` link (CON-34, first half) | S | none |
| 4 | `app:` the iPhone app: sign-in, link, page in a `WebView` (AGT-148) | M | signs in; sits at a Claude-loop table from the phone |
| 5 | `table:` `ResponsesSession`, `FakeTransport`, `DirectTransport`, `loop` setting (AGT-149) | M | none |
| 6 | `table:` relay wire, `RelayHub`, `RelayTransport`, guards, no-token test, `phone` profile (CON-34, second half) | M | none |
| 7 | `app:` the relay client (CON-35) | M | one call through the phone |
| 8 | `table:` the drop and resend, the waiting lines through Vera (CON-36) | S | locks the phone mid-scene |
| 9 | the exit from the phone (CON-37) | run | plays it, about 35 min |

PR 3 and 4 come before AGT-149 so that the new app is on Stas's phone as early as possible, with the table still on Claude; from PR 7 the same app carries the calls. Each PR gets the Claude code review comment (🟢 or 🟠) and Stas merges, top of a stack first. Estimate: PRs 1 to 4 tonight (2026-11-28), 5 to 8 over the next day, about 10 to 12 hours of agent work in all. Stas's time: about 2 hours, mostly the exit run and the reviews.

## 9. Notes the rows gain when their PRs land

- **AGT-149:** no longer waits on AGT-150's Claude benches, since `AgentSession` stays beside it (§3); terra for every agent in the `phone` profile only.
- **CON-34:** split into the listener half (PR 3) and the relay half (PR 6); the link is `fineprint://`.
- **AGT-148, CON-35:** land in nat20-app as `Packages/TableKit` plus `ios/FinePrint`.
- **CON-36:** `RESTART` in the transport is how a resend reaches the session.

## 10. Lines a player sees, for Vera before Stas

The app: the connect screen, the sign-in sheet, «Нет связи со столом», «Войдите в ChatGPT», the local network prompt. The page: the table waiting for the phone, a signed-out phone, and the ChatGPT texts of `LoginExpired`, `UsageLimitReached` and `PlanNotEligible`. Each is shown to Vera alone, and her answer is quoted in its PR.
