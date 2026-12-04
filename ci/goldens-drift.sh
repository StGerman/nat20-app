#!/usr/bin/env bash
# Have the table's golden screens moved since the app last pulled them (system design §6.2)? Compares
# each file's sha256 in Packages/TableKit/Tests/Goldens/SOURCE with nat20-table `main`'s. A
# difference means the table changed something the page shows and the app has not caught up:
# `ci/pull-goldens.sh <sha>` in an `app: Goldens from table <sha>` PR. Needs `gh` with read access
# to nat20-table. Run from the repository root.
set -euo pipefail
cd "$(dirname "$0")/.."

repo="StGerman/nat20-table"
source_file="Packages/TableKit/Tests/Goldens/SOURCE"
head="$(gh api "repos/$repo/commits/main" --jq .sha)"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

if ! names="$(gh api "repos/$repo/contents/game/test/goldens?ref=$head" --jq '.[] | select(.type == "file") | .name' 2>/dev/null)"; then
  echo "nat20-table main ($head) has no golden screens yet: nothing to compare."
  exit 0
fi
for name in $names; do
  gh api -H "Accept: application/vnd.github.raw" "repos/$repo/contents/game/test/goldens/$name?ref=$head" > "$scratch/$name"
done
(cd "$scratch" && shasum -a 256 * | sort -k2) > "$scratch.main"
tail -n +2 "$source_file" | sort -k2 > "$scratch.app"

if diff -u "$scratch.app" "$scratch.main" > "$scratch.diff"; then
  echo "Goldens match nat20-table main ($head)."
else
  echo "Goldens have drifted from nat20-table main ($head):"
  cat "$scratch.diff"
  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    echo "Goldens have drifted from nat20-table main \`$head\`: run \`ci/pull-goldens.sh $head\`." >> "$GITHUB_STEP_SUMMARY"
  fi
  exit 1
fi
