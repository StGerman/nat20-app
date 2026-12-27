#!/usr/bin/env bash
# The UI tests on a booted simulator: ci/ui-tests.sh <device udid>, from ios/FinePrint.
# When the simulator itself could not start, stop or read the app, the tests it failed run once more, and only
# they. A failed assertion is never run again.
set -euo pipefail

device="$1"
# What XCTest says when the simulator, not the app, is at fault. "Failed to determine hittability" is its own
# error for a screen it could not read in time, never a failed assertion (run 51914706497: 18 s for one look), and
# so is "Timed out while evaluating UI query" (run 51961374137; the whole runner stands still, #140).
simulator='Failed to launch|Failed to terminate|does not have a process ID|Failed to determine hittability|Timed out while evaluating UI query'

run() { # run <log> [-only-testing:…]
  local log="$1"
  shift
  xcodebuild -project FinePrint.xcodeproj -scheme FinePrint -sdk iphonesimulator -destination "id=$device" \
    -derivedDataPath build-sim SWIFT_TREAT_WARNINGS_AS_ERRORS=YES "$@" test 2>&1 | tee "$log" \
    | grep -E 'error:|warning:|Test Case|TEST (SUCCEEDED|FAILED)' || true
  grep -q 'TEST SUCCEEDED' "$log"
}

# With all of iOS's services running, the runner's three cores had a load of 400 to 600, one look at the screen
# took seconds, and tests failed for that alone. Never on a Mac somebody works on: the device stays this way.
if [ -n "${CI:-}" ]; then
  "$(dirname "$0")/lean-simulator.sh" "$device"
  # Boot first and wait: a cold boot inside xcodebuild's launch timeout failed EntryTests (224 s) on 2026-12-05.
  xcrun simctl boot "$device"
  xcrun simctl bootstatus "$device" -b >/dev/null
fi

run ui-test.log && exit 0

errors="$(grep -E 'error: -\[' ui-test.log | sort -u || true)"
others="$(grep 'error:' ui-test.log | grep -vE "error: -\[[^]]+\] : .*($simulator)" || true)"
# One line per failed test, "FinePrintUITests/EntryTests/testName", from "-[FinePrintUITests.EntryTests testName]".
failed="$(sed -nE 's/.*Test Case .-\[([A-Za-z]+)\.([A-Za-z]+) ([A-Za-z0-9]+)\]. failed.*/\1\/\2\/\3/p' ui-test.log | sort -u)"

if [ -z "$errors" ] || [ -n "$others" ] || [ -z "$failed" ]; then
  # A failure with no Test Case line hides its reason: show the log's end.
  tail -n 80 ui-test.log
  exit 1
fi

echo "::warning::The simulator could not start, stop or read the app; running again only: $(echo "$failed" | tr '\n' ' ')"
again=()
while read -r test; do again+=("-only-testing:$test"); done <<<"$failed"
run ui-test-again.log "${again[@]}" || { tail -n 80 ui-test-again.log; exit 1; }
