#!/usr/bin/env bash
# A simulator with only the services an app's UI tests need: ci/lean-simulator.sh <device udid>, while the device
# is shut down. Its launchd reads which services are off from this file as it starts, and keeps to it from then
# on, so this is for a machine that is thrown away. CI's own runner: 278 processes of iOS, and 88 with this.
set -euo pipefail

python3 - "$1" "$(dirname "$0")/simulator-services-off.txt" <<'PY'
import pathlib
import plistlib
import sys

device, names = sys.argv[1:]
store = pathlib.Path(f"/private/var/tmp/com.apple.CoreSimulator.SimDevice.{device}/disabled.plist")
services = plistlib.loads(store.read_bytes()) if store.exists() else {}
lines = pathlib.Path(names).read_text().splitlines()
services.update({line: True for line in lines if line and not line.startswith("#")})
store.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
store.write_bytes(plistlib.dumps(services))
print(f"{sum(services.values())} of iOS's services are off in the simulator")
PY
