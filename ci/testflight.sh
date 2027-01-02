#!/usr/bin/env bash
# Sends this commit's app to TestFlight. On a Mac whose Xcode is signed in to the developer team of
# ios/FinePrint/Local.xcconfig, with `gh` signed in by someone who may read the sounds, after the app's record
# (bundle id dev.nat20.fineprint) is made in App Store Connect. Run from the repository root.
#
#   ci/testflight.sh --check   builds and signs, sends nothing
#   ci/testflight.sh           and uploads it
set -euo pipefail
cd "$(dirname "$0")/.."

send=upload
[[ "${1:-}" == "--check" ]] && send=export

[[ -z "$(git status --porcelain)" ]] || { echo "There are changes here that are not committed." >&2; exit 1; }
# The build number is the commit count, and App Store Connect takes each number once.
[[ "$(git rev-parse --is-shallow-repository)" == false ]] || { echo "A full clone is needed: git fetch --unshallow" >&2; exit 1; }
# The app tells the lobby which wires it speaks (nat20-table CON-167), so the three things it takes from the table
# have to speak the same: the seat's types, the lobby's types and the phone library.
pins=(
  "$(sed -n 's/^nat20-table //p' Packages/TableKit/Tests/Goldens/SOURCE)"
  "$(sed -n 's/^nat20-table //p' Packages/TableKit/Sources/Cloud/LOBBY_SOURCE)"
  "$(sed -n 's|.*/download/phone-\([0-9a-f]*\)/.*|\1|p' Packages/PhoneKit/Package.swift)"
)
spoken=""
for pin in "${pins[@]}"; do
  wires="$(gh api -H "Accept: application/vnd.github.raw" "repos/StGerman/nat20-table/contents/generated/nat20-seat.wires.json?ref=$pin" \
    --jq '[.seat.hash, .relay.hash, .agent.hash] | join(" ")')"
  [[ -z "$spoken" || "$wires" == "$spoken" ]] || { echo "The app's parts of nat20-table speak different wires: ${pins[*]}" >&2; exit 1; }
  spoken="$wires"
done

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
