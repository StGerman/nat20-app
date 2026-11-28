#!/bin/bash
# Prints the udid of the iPhone simulator the tests run on: the first iPhone on the newest iOS runtime.
set -euo pipefail
DEVICE="$(xcrun simctl list devices available -j | python3 -c '
import json, sys, re
found = []
for runtime, rows in json.load(sys.stdin)["devices"].items():
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    if m:
        found += [((int(m.group(1)), int(m.group(2))), row["name"], row["udid"]) for row in rows if row["name"].startswith("iPhone")]
found.sort(key=lambda f: f[0])
if found:
    newest = [f for f in found if f[0] == found[-1][0]]
    print(newest[0][1], newest[0][0], file=sys.stderr)
    print(newest[0][2])
')"
if [ -z "$DEVICE" ]; then
  xcrun simctl list devices available >&2
  echo "no iPhone simulator" >&2
  exit 1
fi
echo "$DEVICE"
