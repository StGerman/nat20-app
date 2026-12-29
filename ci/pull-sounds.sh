#!/usr/bin/env bash
# The game's sounds (docs/picture-book-design.md §8.2). They never go into this repository, which is public:
# the terms they are made under forbid giving them out as files. They lie in a private one, and
# `ci/pull-sounds.sh` brings the commit named in ios/FinePrint/SOUNDS_SOURCE into ios/FinePrint/Sounds/,
# which git ignores and the build copies into the app. `ci/pull-sounds.sh <commit>` moves to a new one and
# writes the names of its files beside the commit; that is its own PR. Needs `gh` signed in by someone who
# may read the private repository. Run from the repository root.
set -euo pipefail
cd "$(dirname "$0")/.."

repo="StGerman/nat20-sounds"
lock="ios/FinePrint/SOUNDS_SOURCE"
folder="ios/FinePrint/Sounds"

commit="${1:-$(sed -n '1s/^nat20-sounds //p' "$lock")}"
commit="$(gh api "repos/$repo/commits/$commit" --jq .sha)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
gh api "repos/$repo/tarball/$commit" > "$work/sounds.tar.gz"
mkdir "$work/all"
tar xzf "$work/sounds.tar.gz" -C "$work/all" --strip-components=1
names="$(cd "$work/all/sounds" && ls lands.json ./*.wav | sed 's|^\./||' | LC_ALL=C sort)"
if [[ $# -gt 0 ]]; then
  printf 'nat20-sounds %s\n%s\n' "$commit" "$names" > "$lock"
elif [[ "$names" != "$(tail -n +2 "$lock")" ]]; then
  echo "$lock names other files than nat20-sounds $commit has" >&2
  exit 1
fi
rm -rf "$folder"
mv "$work/all/sounds" "$folder"
echo "$(wc -l <<< "$names" | tr -d ' ') files of nat20-sounds $commit."
