#!/usr/bin/env bash
# Sends this commit's app to TestFlight. On a Mac whose Xcode is signed in to the developer team of
# ios/FinePrint/Local.xcconfig, with `gh` signed in by someone who may read the sounds, after the app's record
# (bundle id dev.nat20.fineprint) is made in App Store Connect. Run from the repository root, in the same hour as
# the lobby's deploy that goes with it (nat20-table deploy/fly/lobby/README.md): the app and the table have to
# speak the same wire, which this script compares.
#
#   ci/testflight.sh <nat20-table checkout> --check   builds and signs, sends nothing
#   ci/testflight.sh <nat20-table checkout>           and uploads it
set -euo pipefail
cd "$(dirname "$0")/.."

table="${1:?the nat20-table checkout that is deployed}"
send=upload
[[ "${2:-}" == "--check" ]] && send=export

[[ -z "$(git status --porcelain)" ]] || { echo "There are changes here that are not committed." >&2; exit 1; }
# The build number is the commit count, and App Store Connect takes each number once.
[[ "$(git rev-parse --is-shallow-repository)" == false ]] || { echo "A full clone is needed: git fetch --unshallow" >&2; exit 1; }
# Each file is one line of JSON or many, so the values are compared and not the bytes.
python3 - "$table/contract/seat/goldens/wire.json" Packages/TableKit/Tests/Goldens/wire.json <<'PY'
import json, sys

table, app = (json.load(open(path)) for path in sys.argv[1:])
if table != app:
    sys.exit(f"The table and the app speak different wires: {table} and {app}")
PY

ci/pull-sounds.sh
out="$(mktemp -d)"
cat > "$out/options.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key><string>app-store-connect</string>
	<key>destination</key><string>$send</string>
	<key>signingStyle</key><string>automatic</string>
	<key>manageAppVersionAndBuildNumber</key><false/>
	<key>uploadSymbols</key><true/>
</dict>
</plist>
PLIST

(
  cd ios/FinePrint
  xcodegen generate
  # Without netrc and a cache of its own a package's download waits for a Keychain prompt nobody sees.
  xcodebuild -project FinePrint.xcodeproj -scheme FinePrint -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath "$out/build" -archivePath "$out/FinePrint.xcarchive" \
    -packageAuthorizationProvider netrc -packageCachePath "$out/packages" -allowProvisioningUpdates archive
)
app="$out/FinePrint.xcarchive/Products/Applications/FinePrint.app"
say() { /usr/libexec/PlistBuddy -c "Print :$1" "$app/Info.plist"; }
echo "Fine Print $(say CFBundleShortVersionString), build $(say CFBundleVersion), commit $(say FinePrintCommit)"
xcodebuild -exportArchive -archivePath "$out/FinePrint.xcarchive" -exportPath "$out/export" \
  -exportOptionsPlist "$out/options.plist" -allowProvisioningUpdates
echo "Done: $out"
