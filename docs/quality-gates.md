# Quality gates

What a PR must pass before Stas merges it (Stas, 2026-11-28). `ci-ok` in `.github/workflows/ci.yml` is
the one required check on `master`: it is green only when every gate below passed. Every PR runs every
gate, with no path filter, so `ci-ok` always reports. Run the same checks locally before every push:
`ci/lint.sh` and `ci/test.sh`. Never push red.

## Gates

| Gate | Job | What fails it | Rust twin |
|---|---|---|---|
| Lint | `swift-lint` | any SwiftLint warning (`--strict`); findings show as PR annotations (`--reporter github-actions-logging`) | `clippy -D warnings` |
| Format | `swift-lint` | any `swift-format lint --strict` finding; `ci/lint.sh --fix` formats | `cargo fmt --check` |
| Tests | `swift-test` | a failing test, or any compiler warning (`-warnings-as-errors`), in every package under `Packages/` | `cargo test --locked` |
| Pinned dependencies | `swift-test` | a `Package.resolved` that doesn't match `Package.swift` (`--force-resolved-versions`) | `--locked` |
| App build | `ios-app` | the Fine Print app (`ios/FinePrint`) not building or not linking for a real iPhone in Release, unsigned, or any compiler warning | `cargo build` |
| UI tests | `ios-app` | a failing XCUITest in `ios/FinePrint/UITests` on the simulator: the entry states, the scanner, a deep link, the camera refused, leave and return, the dock folded and whole, against a fake table on `127.0.0.1`. A test whose app the simulator could not launch, terminate or read runs once more, alone (`ci/ui-tests.sh`); a failed assertion never does | none |

## Limits (`.swiftlint.yml`)

| Rule | Limit |
|---|---|
| `file_length` | 300 lines, comment-only lines not counted |
| `function_body_length` | 40 lines between `{` and `}`, comments and blank lines not counted |
| `function_parameter_count` | 5, default parameters counted |
| `type_body_length` | 300 lines |
| `cyclomatic_complexity` | 12, `switch` cases not counted |
| `line_length` | 140, URLs not counted |
| `nesting` | types 2, functions 3 |
| `large_tuple` | 3 |

Plus opt-in rules that catch real bugs (`force_unwrapping`, `implicitly_unwrapped_optional` and others
listed in `.swiftlint.yml`; `force_try` is on by default). A `swiftlint:disable` says why on the same line.

`Packages/TableKit/Sources/Screen` is a pure function of what the table sent (picture-book system design
N2), held by two custom rules: `screen_pure_imports` (imports `Foundation` and `Seat` only) and
`screen_no_world` (no `Date(`, `.now`, `random`, `UUID(`, `URLSession`, `DispatchQueue`, `Task {`).

## Tests

- Swift Testing (`@Test`, `#expect`, `#require`), no XCTest. `@Suite(.serialized)` where a fake holds
  static state, such as a `URLProtocol` stub. XCTest only for UI tests, in their own target
  (`FinePrintUITests`); what a UI test sets at launch (`-uitest…`) is read in a debug build only.
- Fakes only: a `URLProtocol` stub or a real listener on `127.0.0.1`, never a real account or model
  (nat20-table decision 0080). The phone itself is Stas's run.
- Logic lives in Swift packages under `Packages/`, tested with `swift test` on macOS; the app target
  builds and runs its simulator tests in its own job.
- Coverage is reported in the job summary, never gated.

## Not gated

- `swiftlint analyze` (`unused_import`, `unused_declaration`): needs a build log; it joins when a package
  builds in CI.
- `goldens-drift` (weekly, `.github/workflows/goldens-drift.yml`): the app's goldens against nat20-table
  `main`'s; red means `ci/pull-goldens.sh` is owed. Reads nat20-table with the `TABLE_READ_TOKEN` secret.

## Adding a gate

A new CI job joins `needs:` of `ci-ok` in the same PR, and gets a row above.

## Dependencies

Dependabot (`.github/dependabot.yml`) opens weekly PRs for GitHub Actions and Swift packages, after a
cooldown of 3 days for a patch and 7 for a minor or major release; security updates skip it. Actions are
pinned by commit SHA and SwiftLint by sha256. CI is the gate; Stas merges.

## Language server (sourcekit-lsp)

Not a gate, but the same diagnostics while writing. `sourcekit-lsp` ships with Xcode. Claude Code uses
it through the official `swift-lsp` plugin, enabled for this repo in `.claude/settings.json`; install it
once per Mac with `claude plugin install swift-lsp@claude-plugins-official --scope project`. Claude then
sees compiler diagnostics after every edit and can jump to definitions. Packages under `Packages/` work
as they are. The Xcode app target needs a build server: `brew install xcode-build-server`, then
`xcode-build-server config -project <App>.xcodeproj -scheme <App>` in its folder (the `buildServer.json`
it writes holds machine paths and is ignored by git). Cloud sessions don't start language servers.
