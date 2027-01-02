#!/usr/bin/env bash
# The shaders of "Who's where" (Packages/TableKit/Sources/Scenery/Scenery.metal), compiled into one library
# for the iPhone, one for its simulator and one for the Mac, in Sources/Scenery/Shaders/. Stas's Mac has no
# Metal Toolchain, so they are committed and Xcode never compiles the source. Needs a Mac that has one:
# CI runs this on every PR and, when the source changed, gives the new libraries as the artifact `shaders`.
#
#   ci/build-shaders.sh           compile, and write the source's hash beside the libraries
#   ci/build-shaders.sh --check   compile too, and fail when the committed ones are of another source
set -euo pipefail
cd "$(dirname "$0")/../Packages/TableKit/Sources/Scenery"

want="$(shasum -a 256 Scenery.metal | cut -d' ' -f1)"
have="$(cat Shaders/SOURCE 2>/dev/null || true)"
mkdir -p Shaders
build() { xcrun -sdk "$1" metal -std=metal3.2 -target "$2" Scenery.metal -o "Shaders/Scenery-$1.metallib"; }
build iphoneos air64-apple-ios26.0
build iphonesimulator air64-apple-ios26.0-simulator
build macosx air64-apple-macos26.0
echo "$want" > Shaders/SOURCE
if [[ "${1:-}" == --check && "$have" != "$want" ]]; then
  echo "Scenery.metal changed: commit the libraries of this run's artifact 'shaders' to Sources/Scenery/Shaders/." >&2
  exit 1
fi
