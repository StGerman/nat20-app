#!/usr/bin/env bash
# Diagnosis only, never merged: every UI test three times over on CI's own light simulator (many-*), or one
# swipe 25 times on an app that keeps standing still, as it is and with ci/fix.patch (frozen, frozen-fixed).
# ci/lab.sh <way>, from ios/FinePrint.
set -uo pipefail
way="$1" here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p lab
xcrun simctl list devices available >lab/devices.txt
device="$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
runtimes = json.load(sys.stdin)["devices"]
def version(key):
    m = re.search(r"iOS-(\d+)-(\d+)", key)
    return (int(m.group(1)), int(m.group(2))) if m else (0, 0)
ios = sorted((k for k in runtimes if version(k) >= (26, 0)), key=version, reverse=True)
print([d for k in ios for d in runtimes[k] if d["name"].startswith("iPhone")][0]["udid"])
')"
grep "$device" lab/devices.txt
"$here/weather.sh" lab/weather.log &
weather=$!
say() { echo "== $(date -u +%H:%M:%S) $*" | tee -a lab/weather.log; }
say boot
"$here/lean-simulator.sh" "$device"
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b >lab/boot.log 2>&1
say suite
flags=(-project FinePrint.xcodeproj -scheme FinePrint -sdk iphonesimulator -destination "id=$device"
  -derivedDataPath build-sim SWIFT_TREAT_WARNINGS_AS_ERRORS=YES)
if [[ "$way" == frozen* ]]; then
  (cd "$here/.." && git apply ci/probe.patch)
  [[ "$way" == *fixed ]] && (cd "$here/.." && git apply ci/fix.patch)
  git -C "$here/.." diff --stat
  xcodebuild "${flags[@]}" build-for-testing >lab/build.log 2>&1
  "$here/freeze.sh" &
  freeze=$!
  xcodebuild "${flags[@]}" -test-iterations 25 \
    -only-testing:FinePrintUITests/PaceTests/testANewLineLeavesTheReaderWhereTheyAre \
    test-without-building >lab/suite.log 2>&1
  kill "$freeze"
  pkill -CONT -f 'FinePrint\.app/FinePrint( |$)'
  xcrun simctl spawn "$device" log show --last 60m --style compact \
    --predicate 'subsystem == "dev.nat20.probe"' >lab/probe.log 2>&1
else
  xcodebuild "${flags[@]}" -test-iterations 3 test >lab/suite.log 2>&1
fi
say end
kill "$weather"
grep -hE 'error:|Test Case.*(passed|failed)|TEST .*(SUCCEEDED|FAILED)' lab/suite.log
[ -f lab/freeze.log ] && wc -l lab/freeze.log
exit 0
