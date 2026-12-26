#!/usr/bin/env bash
# Diagnosis only, never merged: one suite, then the swipe again and again. ci/lab.sh <way>, from ios/FinePrint.
set -uo pipefail
way="$1" here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p lab
xcrun simctl list devices available >lab/devices.txt
device="$(xcrun simctl list devices available -j | WAY="$way" python3 -c '
import json, os, re, sys
runtimes = json.load(sys.stdin)["devices"]
def version(key):
    m = re.search(r"iOS-(\d+)-(\d+)", key)
    return (int(m.group(1)), int(m.group(2))) if m else (0, 0)
ios = sorted((k for k in runtimes if version(k) >= (26, 0)), key=version, reverse=True)
phones = [d for k in ios for d in runtimes[k] if d["name"].startswith("iPhone")]
small = [d for d in phones if re.fullmatch(r"iPhone \d+e", d["name"])]
print((small if os.environ["WAY"].startswith("small") and small else phones)[0]["udid"])
')"
grep "$device" lab/devices.txt
"$here/weather.sh" lab/weather.log &
weather=$!
[[ "$way" == *lean* ]] && "$here/lean-simulator.sh" "$device"
say() { echo "== $(date -u +%H:%M:%S) $*" | tee -a lab/weather.log; }
say boot
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b >lab/boot.log 2>&1
say suite
flags=(-project FinePrint.xcodeproj -scheme FinePrint -sdk iphonesimulator -destination "id=$device"
  -derivedDataPath build-sim SWIFT_TREAT_WARNINGS_AS_ERRORS=YES)
[[ "$way" == *fixed ]] && (cd "$here/.." && git apply ci/fix.patch && git diff --stat)
xcodebuild "${flags[@]}" build-for-testing >lab/build.log 2>&1
"$here/freeze.sh" &
freeze=$!
xcodebuild "${flags[@]}" -test-iterations 25 -resultBundlePath lab.xcresult \
  -only-testing:FinePrintUITests/PaceTests/testANewLineLeavesTheReaderWhereTheyAre test-without-building >lab/suite.log 2>&1
kill "$freeze"
pkill -CONT -f 'FinePrint.app/FinePrint$'
say end
kill "$weather"
ps -Axo pcpu=,rss=,comm= | sort -rn >lab/processes.txt
xcrun simctl spawn "$device" launchctl list >lab/services.txt 2>&1
xcrun simctl spawn "$device" log show --last 60m --style compact --predicate 'subsystem == "dev.nat20.probe"' >lab/probe.log 2>&1
grep -hE 'error:|Test Case.*(passed|failed)|TEST .*(SUCCEEDED|FAILED)' lab/suite.log
mkdir -p pictures
xcrun xcresulttool export attachments --path lab.xcresult --output-path pictures >/dev/null
python3 - <<'PY'
import json, pathlib, shutil
for test in json.loads(pathlib.Path("pictures/manifest.json").read_text()):
    for a in test["attachments"]:
        if "LOST" in a.get("suggestedHumanReadableName", ""):
            shutil.copy(pathlib.Path("pictures") / a["exportedFileName"], "lab/" + a["exportedFileName"])
            print(a["suggestedHumanReadableName"], a["exportedFileName"])
PY
