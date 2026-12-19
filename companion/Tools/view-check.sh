#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out=.build/test
for input in Sources/DoOnceCore/*.swift; do
  if [[ ! -f "$out/libDoOnceCore.a" || "$input" -nt "$out/libDoOnceCore.a" ]]; then
    echo "Run Tools/swift.sh test first." >&2
    exit 2
  fi
done
sources=()
for item in Sources/DoOnce/*.swift; do
    if [[ "$item" != */EntryPoint.swift ]]; then sources+=("$item"); fi
done
xcrun swiftc -parse-as-library -swift-version 6 -D OWNED_CHAT_TEST -target "$(uname -m)-apple-macosx14.0" \
  -module-cache-path .build/modules -I "$out" -L "$out" -lDoOnceCore \
  "${sources[@]}" Tools/NativeConversation.swift Tools/ViewChecks.swift -o "$out/ViewChecks"
exec "$out/ViewChecks" "$@"
