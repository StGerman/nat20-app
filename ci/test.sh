#!/usr/bin/env bash
# Swift package tests (docs/quality-gates.md): `swift test` in every package under Packages/, with
# warnings as errors, as the Rust crates build under -D warnings. Swift Testing (@Test, #expect) for
# new code; fakes only, never a real account or model (decision 0080). Run from the repository root.
# The app target's simulator tests are the iOS workflow's, not this script's.
set -euo pipefail
cd "$(dirname "$0")/.."

shopt -s nullglob
packages=(Packages/*/Package.swift)
if [[ ${#packages[@]} -eq 0 ]]; then
  echo "No Swift packages yet."
  exit 0
fi
for manifest in "${packages[@]}"; do
  dir="$(dirname "$manifest")"
  echo "== swift test: $dir"
  swift test --package-path "$dir" --force-resolved-versions -Xswiftc -warnings-as-errors --enable-code-coverage
  # Coverage is reported, never gated (the 4a design, 2026-11-28).
  codecov="$(swift test --package-path "$dir" --show-codecov-path)"
  line="$(python3 -c 'import json,sys; t=json.load(open(sys.argv[1]))["data"][0]["totals"]["lines"]; print("%.1f%% of %d lines" % (t["percent"], t["count"]))' "$codecov")"
  echo "Coverage $dir: $line"
  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then echo "- \`$dir\`: $line covered" >> "$GITHUB_STEP_SUMMARY"; fi
done
echo "Swift tests green."
