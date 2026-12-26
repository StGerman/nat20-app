#!/usr/bin/env bash
# Diagnosis only: watches the app in the simulator while the pace tests run, and samples it while it is busy.
# ci/pen-stall.sh <device udid> <times>, from ios/FinePrint.
set -uo pipefail
device="$1" times="$2"
mkdir -p stall
xcrun simctl spawn "$device" log stream --level debug --predicate 'subsystem == "dev.nat20.probe"' >stall/probe.log 2>&1 &
stream=$!
(
  last="" was=0 sampled=0
  while true; do
    pid="$(pgrep -f 'FinePrint.app/FinePrint' | head -1)"
    if [ -n "$pid" ]; then
      t="$(ps -o time= -p "$pid" | awk -F: '{s=0; for(i=1;i<=NF;i++) s=s*60+$i; printf "%d", s*100}')"
      if [ "$pid" = "$last" ]; then
        busy=$((${t:-0} - was))
        echo "$(date -u +%H:%M:%S) pid=$pid busy=${busy}cs/1s load=$(sysctl -n vm.loadavg)"
        if [ "$busy" -gt 70 ] && [ "$sampled" -lt 60 ]; then
          sampled=$((sampled + 1))
          sudo -n sample "$pid" 1 -mayDie -file "stall/sample-$(date -u +%H%M%S)-$pid.txt" >/dev/null 2>&1 \
            || sample "$pid" 1 -mayDie -file "stall/sample-$(date -u +%H%M%S)-$pid.txt" >/dev/null 2>&1
        fi
      fi
      last="$pid" was="${t:-0}"
    fi
    sleep 1
  done
) >stall/busy.log 2>&1 &
watch=$!
(while true; do echo "== $(date -u +%H:%M:%S)"; top -l 2 -s 1 -n 8 -o cpu -stats pid,command,cpu,time | tail -9; sleep 6; done) >stall/top.log 2>&1 &
tops=$!
xcodebuild -project FinePrint.xcodeproj -scheme FinePrint -sdk iphonesimulator -destination "id=$device" \
  -derivedDataPath build-sim -test-iterations "$times" \
  -only-testing:FinePrintUITests/PaceTests/testTheStoryIsWrittenOut \
  -only-testing:FinePrintUITests/PaceTests/testTheStoryNeverStopsShort \
  -only-testing:FinePrintUITests/PaceTests/testTheTextSpeedIsChosenInSettings \
  -only-testing:FinePrintUITests/PaceTests/testANewLineLeavesTheReaderWhereTheyAre \
  test >stall/test.log 2>&1
grep -E 'error:|Test Case.*(passed|failed)|TEST (SUCCEEDED|FAILED)' stall/test.log
kill "$stream" "$watch" "$tops"
