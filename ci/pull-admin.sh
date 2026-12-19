#!/usr/bin/env bash
# The table server's `/admin` types for the Mac's table launcher (nat20-table CON-106, decision 0148):
# `ci/pull-admin.sh <nat20-table commit>` fetches `generated/Admin.generated.swift` (made by the table's
# `cargo run -p xtask -- gen` from crates/nat20-seat-contract) at that commit into Launcher/, and writes
# the commit beside it. Never edited by hand. Needs `gh` signed in. Run from the repository root.
set -euo pipefail
cd "$(dirname "$0")/.."

commit="${1:?usage: ci/pull-admin.sh <nat20-table commit>}"
repo="StGerman/nat20-table"
dir="Packages/TableKit/Sources/Launcher"
fetched="$(mktemp)"
trap 'rm -f "$fetched"' EXIT
gh api -H "Accept: application/vnd.github.raw" "repos/$repo/contents/generated/Admin.generated.swift?ref=$commit" > "$fetched"
mkdir -p "$dir"
mv "$fetched" "$dir/Admin.generated.swift"
trap - EXIT
echo "nat20-table $commit" > "$dir/ADMIN_SOURCE"
echo "Admin types from nat20-table $commit."
