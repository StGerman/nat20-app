#!/usr/bin/env bash
# Swift lint and format check (docs/quality-gates.md): SwiftLint --strict plays clippy's part,
# swift-format lint --strict plays `cargo fmt --check`. Run from the repository root:
#   ci/lint.sh            check
#   ci/lint.sh --fix      apply swift-format and SwiftLint's autocorrect, then check
# SwiftLint: $SWIFTLINT if set, else the one on PATH (brew install swiftlint). CI sets SWIFTLINT to
# the pinned release it downloaded and checked.
set -euo pipefail
cd "$(dirname "$0")/.."

SWIFTLINT="${SWIFTLINT:-swiftlint}"
# CI sets SWIFTLINT_REPORTER=github-actions-logging so findings land as annotations on the PR.
REPORTER=(); [[ -n "${SWIFTLINT_REPORTER:-}" ]] && REPORTER=(--reporter "$SWIFTLINT_REPORTER")
# Every Swift file of the client, but the types nat20-table generates (ci/pull-goldens.sh, ci/pull-admin.sh, ci/pull-lobby.sh, ci/pull-phone.sh).
swift_files() {
  find Packages ios mac -name '*.swift' -not -name 'Wire.generated.swift' -not -name 'Admin.generated.swift' -not -name 'Lobby.generated.swift' -not -name 'Nat20Phone.generated.swift' -not -path '*/.build/*' -not -path '*/build/*' \
    -not -path '*/build-*/*' 2>/dev/null | sort || true
}
FILES="$(swift_files)"

if [[ "${1:-}" == "--fix" && -n "$FILES" ]]; then
  echo "$FILES" | tr '\n' '\0' | xargs -0 xcrun swift-format format --in-place
  "$SWIFTLINT" --fix --quiet
fi

"$SWIFTLINT" lint --strict --quiet ${REPORTER[@]+"${REPORTER[@]}"}
if [[ -n "$FILES" ]]; then
  echo "$FILES" | tr '\n' '\0' | xargs -0 xcrun swift-format lint --strict
fi
echo "Swift lint clean."
