#!/bin/bash
# Bundle the already built executables. No network or developer account needed.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/.build/apps"
mkdir -p "$out"
if [[ ! -f "$out/DoOnce.icns" || Tools/Icon.swift -nt "$out/DoOnce.icns" ]]; then
  xcrun swiftc -parse-as-library -swift-version 6 -module-cache-path "$PWD/.build/modules" Tools/Icon.swift -o "$out/DrawIcon"
  "$out/DrawIcon" "$out/DoOnce.iconset"
  iconutil -c icns "$out/DoOnce.iconset" -o "$out/DoOnce.icns"
fi
# Stage outside iCloud Desktop. Finder metadata on partially built bundles
# otherwise invalidates codesign before the archives are written.
stage=$(mktemp -d "${TMPDIR:-/tmp}/DoOnceBundle.XXXXXXXX")
# Use the physical, canonical path when running the signed bundle. Aliased
# /var paths with redundant slashes can trigger spurious launch warnings.
stage=$(cd "$stage" && pwd -P)
service_entry() {
  cat <<EOF
  <dict>
    <key>NSMenuItem</key><dict><key>default</key><string>$2 with $name</string></dict>
    <key>NSMessage</key><string>reviewSelection</string>
    <key>NSUserData</key><string>$1</string>
    <key>NSPortName</key><string>$name</string>
    <key>NSSendTypes</key><array><string>public.utf8-plain-text</string><string>NSStringPboardType</string></array>
    <key>NSRequiredContext</key><dict/>
  </dict>
EOF
}
for mode in offline build; do
  name=DoOnce
  key=companion
  options=()
  if [[ "$mode" == offline ]]; then
    name='DoOnce Offline'
    key=offline
    options=(--entitlements "$PWD/Resources/Offline.entitlements")
  fi
  executable=".build/$mode/DoOnce"
  for input in Sources/DoOnce/*.swift Sources/DoOnceCore/*.swift Tools/swift.sh; do
    if [[ ! -f "$executable" || "$input" -nt "$executable" ]]; then
      echo "Missing or stale $mode build. Run Tools/swift.sh $mode first." >&2
      exit 1
    fi
  done
  app="$stage/$name.app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  cp "$out/DoOnce.icns" "$app/Contents/Resources/DoOnce.icns"
  cp ".build/$mode/DoOnce" "$app/Contents/MacOS/DoOnce"
  cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleName</key><string>$name</string>
  <key>CFBundleDisplayName</key><string>$name</string>
  <key>CFBundleExecutable</key><string>DoOnce</string>
  <key>CFBundleIdentifier</key><string>local.doonce.$key</string>
  <key>CFBundleIconFile</key><string>DoOnce</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.5.0</string>
  <key>CFBundleVersion</key><string>6</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSQuitAlwaysKeepsWindows</key><false/>
  <key>NSServices</key><array>
$(service_entry reply "Check reply")
$(service_entry request "Prepare request")
$(service_entry edit "Compare my edit")
  </array>
</dict></plist>
EOF
  if [[ "$mode" == build ]]; then
    plutil -remove NSServices "$app/Contents/Info.plist"
    plutil -insert LSUIElement -bool YES "$app/Contents/Info.plist"
  fi
  plutil -lint "$app/Contents/Info.plist"
  if [[ "$mode" == offline ]]; then
    codesign --force --options runtime --sign - --timestamp=none "${options[@]}" "$app"
  else
    codesign --force --options runtime --sign - --timestamp=none "$app"
  fi
  codesign --verify --strict --verbose=1 "$app"
done
printf '%s\n' "$stage" > "$out/stage.txt"
printf '%s\n' "$stage"
