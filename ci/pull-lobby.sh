#!/usr/bin/env bash
# The lobby's types for the app (nat20-table CON-73, decisions 0139 and 0141):
# `ci/pull-lobby.sh <nat20-table commit>` fetches `generated/Lobby.generated.swift` (made by the table's
# `cargo run -p xtask -- gen` from crates/nat20-seat-contract) at that commit into Cloud/, and writes
# the commit beside it. Never edited by hand. Needs `gh` signed in. Run from the repository root.
set -euo pipefail
cd "$(dirname "$0")/.."

commit="${1:?usage: ci/pull-lobby.sh <nat20-table commit>}"
repo="StGerman/nat20-table"
dir="Packages/TableKit/Sources/Cloud"
fetched="$(mktemp)"
trap 'rm -f "$fetched"' EXIT
gh api -H "Accept: application/vnd.github.raw" "repos/$repo/contents/generated/Lobby.generated.swift?ref=$commit" > "$fetched"
mkdir -p "$dir"
mv "$fetched" "$dir/Lobby.generated.swift"
trap - EXIT
echo "nat20-table $commit" > "$dir/LOBBY_SOURCE"
echo "Lobby types from nat20-table $commit."
