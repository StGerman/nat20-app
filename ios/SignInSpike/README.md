# Sign-in spike: Sign in with ChatGPT on a real iPhone

A throwaway app with one question (Stas, 2026-11-28): **can the iPhone sign in with ChatGPT by itself, with no Mac running?** The answer picks the client and server split in "Where the table lives": if the phone signs in, the table can live on a server and the phone calls the model (variant 4); if not, the table stays on the Mac (variant 1, decision 0100 B). iOS development is otherwise frozen; this spike is the one exception, and it is not the app.

It runs the same open-source flow as the spike on the Mac (`engine/siwc/spike.mjs` in the project files):

1. A listener on `127.0.0.1:1455` inside the app.
2. The sign-in page, in one of two browsers:
   - **Sheet in the app** (`ASWebAuthenticationSession`): the app stays in front, so its listener stays alive.
   - **Safari app**: the app goes to the background with about 30 seconds of borrowed time. This one tests whether the listener lives long enough.
3. The browser comes back to `http://127.0.0.1:1455/auth/callback` with the code. The app closes the sheet itself.
4. The code for an access token and a refresh token (PKCE S256). The refresh token and the client id go into the Keychain.
5. One streamed `POST /v1/responses` call to `gpt-6.1-terra` with `store: false`.
6. One refresh.

The screen shows each step as it happens. **Copy the report** puts it on the clipboard. The report holds the device, the iOS version, timings, token counts and the model's one sentence. It never holds a token, a code, your email or the full client id.

## Run it on your iPhone

You need Xcode 27, `xcodegen` (`brew install xcodegen`, already there if you built the Glass Table shell), the phone with Developer Mode on, and a ChatGPT account.

```
git clone https://github.com/StGerman/nat20-app ~/Code/nat20-app   # once
cd ~/Code/nat20-app && git fetch origin && git switch app/ios-siwc-spike && git pull
cd ios/SignInSpike
cp ~/Code/nat20-table/shell/Local.xcconfig .   # your team, the same one the shell uses
xcodegen generate && open SignInSpike.xcodeproj
```

Pick the phone at the top of the Xcode window and press Run. If you have no `Local.xcconfig`, pick your team in target SignInSpike, Signing & Capabilities, the same way as for the shell. If the phone refuses the first launch, trust yourself in Settings, General, VPN & Device Management.

Then three tries, copying the report after each:

1. **Sheet.** Leave the picker on "Sheet in the app" and tap "Sign in with ChatGPT". Sign in on the page. The sheet closes by itself and steps 3 to 6 fill in.
2. **Second launch.** Swipe the app away, open it again, tap "Refresh and call again". This checks that the Keychain kept the sign-in and that a refresh works after a cold start.
3. **Safari.** Switch the picker to "Safari app" and tap "Sign in with ChatGPT". Sign in in Safari. When Safari says "Signed in. Go back to the app.", switch back to the app. If the sign-in takes longer than about 30 seconds, the report says "background time ran out": that is a finding, not a mistake.

Paste the three reports into the thread. Each run spends one or two short model calls on your subscription.

"Forget the sign-in" removes what the Keychain holds, so the next sign-in registers a new client.

## What the reports decide

| Sheet | Safari | Means |
|---|---|---|
| ok | either | The phone signs in by itself. Variant 4 is open. |
| fails at step 3 | ok | The phone signs in only through Safari, against a clock. Variant 4 works, but needs a better way back than the loopback. |
| fails at step 3 or 4 | fails | This flow does not work on a phone. The table stays on the Mac (variant 1). |
| fails at step 5 with 403 or 429 | | Sign-in works, but the account cannot call the model from this client. Not a phone problem. |

## In CI

`.github/workflows/ios-siwc.yml` builds the app for a real iPhone without signing, and runs `Tests/SignInTests.swift` in the simulator: the PKCE vector from RFC 7636, the authorize URL, the loopback's answers on a real listener reached over HTTP, the stream fold and the Keychain. Nothing in CI signs in or calls a model.
