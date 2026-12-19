#!/bin/bash
# The bridge binary is independent of the menu bar app at runtime.
set -euo pipefail
cd "$(dirname "$0")/.."
mode=build
options=(-O -whole-module-optimization)
if [[ "${1:-}" == test ]]; then
  mode=test
  options=(-D BRIDGE_FIXTURE)
fi
out=".build/$mode"
for input in Sources/DoOnceCore/*.swift; do
  if [[ ! -f "$out/libDoOnceCore.a" || "$input" -nt "$out/libDoOnceCore.a" ]]; then
    echo "Run Tools/swift.sh $mode first." >&2
    exit 2
  fi
done
xcrun swiftc -parse-as-library -swift-version 6 -target "$(uname -m)-apple-macosx14.0" \
  -module-cache-path .build/modules -I "$out" -L "$out" -lDoOnceCore \
  "${options[@]}" Browser/Bridge.swift Browser/Host.swift -o "$out/DoOnceBridge"
codesign --force --options runtime --sign - --timestamp=none "$out/DoOnceBridge"
codesign --verify --strict "$out/DoOnceBridge"
if [[ "$mode" == test ]]; then
  for item in Browser/Extension/*.js; do node --check "$item"; done
  node --test Tools/browser-check.cjs
fi
