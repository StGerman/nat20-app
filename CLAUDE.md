# CLAUDE.md

Fine Print on variant 4a (Stas, 2026-11-28): the table server in nat20-table composes every model call, and the human's own device (iPhone or Mac app) signs in with ChatGPT and makes the call. This repo holds the Swift client, the iPhone first and then the Mac, kept apart from the old code in nat20-table: the app in `ios/FinePrint/`, its logic and views in `Packages/TableKit/`, and the brief.

Read `docs/brief.md` first. It holds the goal, the fixed inputs from [StGerman/nat20-table](https://github.com/StGerman/nat20-table), the environment facts, the relay wire, the boundaries and the PR steps. When this file and the brief disagree, the brief wins and this file gets fixed.

- nat20-table's `CLAUDE.md` Rules 1, 3, 4, 7, 8 and 9 hold here as written, with the prefix `app:` for PR titles and `app/<short-description>` for branches.
- The native table's screens are designed in `docs/picture-book-design.md` (how it looks), `docs/picture-book-spec.md` (how it behaves) and `docs/picture-book-system-design.md` (how it is built). Their drawn prototype is the canvas https://claude.ai/artifact/QdTgMytUhzNxjBbZvYmtXw, with the pages Screens, Dock, States, Fight dock, Scene opening and Glass; a PR that draws a screen is checked against it.
- Merging follows nat20-table decisions 0125 and 0126 and its Rule 8: every PR gets `/code-review high` and a 🟢 or 🟠 verdict on its current head; once `ci-ok` is green and the head carries 🟢, the thread turns on auto-merge. The gate runs from the base branch, so after posting a verdict the thread re-runs all jobs of the PR's latest `merge-gate` run. A PR that touches `docs/`, `CLAUDE.md`, `.claude/` or `.github/` (except a PR of Dependabot's commits only) also waits for Stas's own `/lgtm` comment after the last push (`lgtm.yml` re-runs the gate), and so does a PR after its fifth 🟠: it only loses auto-merge, the thread tells him and work goes on.
- Docs and code comments in English; the table plays in Russian or English.
- Before every push of Swift: `ci/lint.sh` and `ci/test.sh`; the gates, limits and test rules are `docs/quality-gates.md` (`brew install swiftlint`). Never push red.
