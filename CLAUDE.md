# CLAUDE.md

Fine Print on variant 4a (Stas, 2026-11-28): the table server in nat20-table composes every model call, and the human's own device (iPhone or Mac app) signs in with ChatGPT and makes the call. This repo holds the Swift client, the iPhone first and then the Mac, kept apart from the old code in nat20-table, and its spikes: the iPhone sign-in spike (`ios/SignInSpike/`) and the brief.

Read `docs/brief.md` first. It holds the goal, the fixed inputs from [StGerman/nat20-table](https://github.com/StGerman/nat20-table), the environment facts, the relay wire, the boundaries and the PR steps. When this file and the brief disagree, the brief wins and this file gets fixed.

- nat20-table's `CLAUDE.md` Rules 1, 3, 4, 7, 8 and 9 hold here as written, with the prefix `app:` for PR titles and `app/<short-description>` for branches.
- Stas merges. Every PR gets a Claude code review comment, 🟢 or 🟠.
- Docs and code comments in English; the table plays in Russian or English.
- Before every push of Swift: `ci/lint.sh` (SwiftLint `--strict` and swift-format, `docs/system-design.md` §5.5; `brew install swiftlint`) and `ci/test.sh` (`swift test` in each package, warnings as errors, Swift Testing, fakes only). Never push red.
