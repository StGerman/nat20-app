#!/usr/bin/env bash
# The phone library from nat20-table (its crates/nat20-phone, CON-98), never copied by hand:
# `ci/pull-phone.sh <table-commit>` takes the release `phone-<commit>` that the table's phone-lib.yml
# made of that commit, writes its address and checksum into Packages/PhoneKit/Package.swift, and
# fetches the Swift glue made with it. The library and the glue go together, so both come from one
# commit, and with them the licences of the crates inside, which Credits shows. Moving to a new one is
# its own PR, `app: Phone library from table <sha>`. Needs `gh` signed in. Run from the repository root.
set -euo pipefail
cd "$(dirname "$0")/.."

commit="${1:?usage: ci/pull-phone.sh <nat20-table commit>}"
repo="StGerman/nat20-table"
package="Packages/PhoneKit/Package.swift"
glue="Packages/PhoneKit/Sources/PhoneLine/Nat20Phone.generated.swift"
licences="Packages/PhoneKit/Sources/PhoneLine/Resources/licences.txt"

commit="$(gh api "repos/$repo/commits/$commit" --jq .sha)"
url="https://github.com/$repo/releases/download/phone-${commit:0:12}/Nat20Phone.xcframework.zip"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
curl -fsSL -o "$work/lib.zip" "$url"
checksum="$(shasum -a 256 "$work/lib.zip" | cut -d' ' -f1)"
gh api -H "Accept: application/vnd.github.raw" "repos/$repo/contents/generated/phone/Nat20Phone.generated.swift?ref=$commit" > "$work/table-glue"
# What the library calls back is public: nothing in Swift calls it, so a Release build drops it
# otherwise and the app does not link.
sed '/^@_cdecl/{n;s/^func /public func /;}' "$work/table-glue" > "$work/glue"
if grep -A1 '^@_cdecl' "$work/glue" | grep -q '^func '; then
  echo "a callback of the library is not public" >&2
  exit 1
fi
unzip -p "$work/lib.zip" Nat20Phone.xcframework/licences.txt > "$work/licences"

python3 - "$package" "$url" "$checksum" <<'PY'
import re, sys
path, url, checksum = sys.argv[1:]
text = open(path).read()
text, urls = re.subn(r'url: "[^"]*Nat20Phone\.xcframework\.zip"', f'url: "{url}"', text)
text, sums = re.subn(r'checksum: "[0-9a-f]{64}"', f'checksum: "{checksum}"', text)
if (urls, sums) != (1, 1):
    sys.exit(f"{path}: no one place for the library's address and checksum")
open(path, "w").write(text)
PY
mv "$work/glue" "$glue"
mv "$work/licences" "$licences"
echo "Phone library of nat20-table $commit, sha256 $checksum"
