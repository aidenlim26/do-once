#!/bin/bash
# Offline compiler path for Macs with only Command Line Tools, including mixed SwiftPM interfaces.
set -euo pipefail
cd "$(dirname "$0")/.."
action=${1:-test}
out="$PWD/.build/$action"
mkdir -p "$out"
dev=$(xcode-select -p)
frameworks="$dev/Library/Developer/Frameworks"
if [[ ! -d "$frameworks/Testing.framework" ]]; then frameworks="$dev/Platforms/MacOSX.platform/Developer/Library/Frameworks"; fi
swift=(/usr/bin/xcrun swiftc -swift-version 6 -parse-as-library -target "$(uname -m)-apple-macosx14.0" -module-cache-path "$PWD/.build/modules" -I "$out" -L "$out")
opts=(-O -whole-module-optimization)
case "$action" in
  test) opts=(-enable-testing) ;;
  offline|build) ;;
  probe) "${swift[@]}" Tools/FieldProbe.swift -o "$out/FieldProbe"; exit ;;
  *) echo "Use test, probe, build or offline" >&2; exit 2 ;;
esac
"${swift[@]}" "${opts[@]}" -emit-library -static -module-name DoOnceCore -emit-module -emit-module-path "$out/DoOnceCore.swiftmodule" Sources/DoOnceCore/*.swift -o "$out/libDoOnceCore.a"
if [[ "$action" == test ]]; then
  "${swift[@]}" -F "$frameworks" -Xlinker -rpath -Xlinker "$frameworks" -Xlinker -rpath -Xlinker "$frameworks/../usr/lib" -lDoOnceCore Tests/DoOnceCoreTests/*.swift Tools/TestMain.swift -o "$out/Tests"
  exec "$out/Tests"
fi
if [[ "$action" == offline ]]; then opts+=(-D OFFLINE_ONLY); fi
"${swift[@]}" "${opts[@]}" -lDoOnceCore Sources/DoOnce/*.swift -o "$out/DoOnce"
