#!/usr/bin/env bash
# Have the table's golden screens or its generated seat wire moved since the app last pulled them
# (system design §6.2)? Compares each file's sha256 in Packages/TableKit/Tests/Goldens/SOURCE with
# nat20-table `main`'s (`contract/seat/goldens/`, before CON-56 `game/test/goldens/`, and `generated/Wire.generated.swift`). A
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

# Where the table keeps its goldens at a commit: contract/seat/goldens/ from CON-56 (table #725),
# game/test/goldens/ before. Only a 404 means the old path; any other error stops the script.
goldens_at() {
  local err
  if err="$(gh api "repos/$repo/contents/contract/seat/goldens?ref=$1" --silent 2>&1)"; then
    echo "contract/seat/goldens"
  elif [[ $err == *"HTTP 404"* ]]; then
    echo "game/test/goldens"
  else
    echo "$err" >&2
    return 1
  fi
}

# Any API error fails the job: a drift check that compared nothing must not pass.
goldens="$(goldens_at "$head")"
names="$(gh api "repos/$repo/contents/$goldens?ref=$head" --jq '.[] | select(.type == "file") | .name')"
for name in $names; do
  gh api -H "Accept: application/vnd.github.raw" "repos/$repo/contents/$goldens/$name?ref=$head" > "$scratch/$name"
done
# The fixtures ci/pull-goldens.sh takes beside the goldens.
for name in arrivals.jsonl go-tape.jsonl thinking-tape.jsonl; do
  gh api -H "Accept: application/vnd.github.raw" "repos/$repo/contents/contract/seat/$name?ref=$head" > "$scratch/$name"
done
gh api -H "Accept: application/vnd.github.raw" "repos/$repo/contents/generated/Wire.generated.swift?ref=$head" > "$scratch/Wire.generated.swift"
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
