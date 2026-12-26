#!/usr/bin/env bash
# Leaves a simulator only the services an app's UI tests need: ci/lean-simulator.sh <device udid>, before the
# device boots. The simulator's launchd reads which services are off from this file when it starts.
set -euo pipefail

python3 - "$1" "$(dirname "$0")/simulator-services-off.txt" <<'PY'
import pathlib, plistlib, sys

device, services = sys.argv[1:]
store = pathlib.Path(f"/private/var/tmp/com.apple.CoreSimulator.SimDevice.{device}/disabled.plist")
off = plistlib.loads(store.read_bytes()) if store.exists() else {}
lines = pathlib.Path(services).read_text().splitlines()
off.update({line: True for line in lines if line and not line.startswith("#")})
store.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
store.write_bytes(plistlib.dumps(off))
print(f"{sum(off.values())} services off in {device}")
PY
