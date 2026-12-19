#!/bin/bash
# One automatic kit and its buildable sources. Do not collect an entire
# checkout, user dictionary, private browser profile or test host.
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$(cat .build/apps/stage.txt)
output="$PWD/../dist"
work=$(mktemp -d "${TMPDIR:-/tmp}/DoOncePackages.XXXXXXXX")
work=$(cd "$work" && pwd -P)
trap 'rm -rf "$work"' EXIT
mkdir -p "$output"
version=0.5.0
cpu=$(uname -m)
if [[ $# -gt 1 || ( $# -gt 0 && "$1" != --include-demo ) ]]; then
  echo "Usage: Tools/package.sh [--include-demo]" >&2
  exit 2
fi
Tools/audit.sh "$stage"
copy_file() {
  [[ -f "$1" && ! -L "$1" ]] || { echo "Expected regular file: $1" >&2; exit 1; }
  mkdir -p "$(dirname "$2")"
  ditto --norsrc --noextattr "$1" "$2"
}
pack_dir() {
  ditto -c -k --norsrc --noextattr --keepParent "$1" "$work/$2"
  unzip -tq "$work/$2"
  unzip -Z1 "$work/$2" > "$work/list"
  if grep -E '(^|/)(\.git|\.build|preferences\.json|.*\.sqlite|.*\.log|\.DS_Store|\.\.|__MACOSX|node_modules)(/|$)' "$work/list"; then
    echo "Unexpected private or generated data in archive" >&2
    exit 1
  fi
}
host=.build/build/DoOnceBridge
for input in Sources/DoOnceCore/*.swift Browser/*.swift Tools/browser.sh; do
  if [[ ! -x "$host" || "$input" -nt "$host" ]]; then
    echo "Missing or stale browser helper. Build with Tools/browser.sh first." >&2
    exit 1
  fi
done
# Signing changes the executable. Verify its inputs against the staged copy.
for input in Sources/DoOnce/*.swift Sources/DoOnceCore/*.swift .build/build/DoOnce Tools/bundle.sh; do
  if [[ "$input" -nt "$stage/DoOnce.app/Contents/MacOS/DoOnce" ]]; then
    echo "Rebuild the standard app and signed bundle first." >&2
    exit 1
  fi
done
folder="$work/DoOnce $version"
mkdir -p "$folder"
ditto --norsrc --noextattr "$stage/DoOnce.app" "$folder/DoOnce.app"
[[ "$(plutil -extract CFBundleShortVersionString raw "$folder/DoOnce.app/Contents/Info.plist")" == "$version" ]]
copy_file "Resources/Start Here.txt" "$folder/Start Here.txt"
for guide in README.md PRIVACY.md VERIFICATION.md; do copy_file "$guide" "$folder/$guide"; done
codesign --verify --strict "$folder/DoOnce.app"
"$folder/DoOnce.app/Contents/MacOS/DoOnce" --self-test
browser_files=("Install for Chrome.command" "Remove browser helper.command"
  Extension/manifest.json Extension/sites.js Extension/conversation.js
  Extension/activation.js Extension/content.js Extension/worker.js)
copy_file "$host" "$folder/Chrome/DoOnceBridge"
for item in "${browser_files[@]}"; do copy_file "Browser/$item" "$folder/Chrome/$item"; done
Tools/audit-browser.sh "$folder/Chrome"
Tools/install-check.sh "$folder/Chrome"
if [[ $# -gt 0 ]]; then
  demo=".build/ui/DoOnce demo.webm"
  for input in Browser/Extension/* Browser/*.swift Tools/chromium-check.cjs Tools/demo-layout.cjs Sources/DoOnceCore/*.swift; do
    if [[ ! -s "$demo" || "$input" -nt "$demo" ]]; then
      echo "Record the current demo with node Tools/chromium-check.cjs --demo" >&2
      exit 1
    fi
  done
  copy_file "Resources/Open demo.html" "$folder/Demo/Open demo.html"
  for item in "DoOnce demo.webm" automatic-{0,draft,1,2,3}.png; do
    copy_file ".build/ui/$item" "$folder/Demo/$item"
  done
fi
binary="DoOnce-Companion-$version-macOS-$cpu.zip"
pack_dir "$folder" "$binary"

source_root="$work/DoOnce $version Source"
mkdir -p "$source_root/companion" "$source_root/evaluation"
for item in Package.swift README.md PRIVACY.md VERIFICATION.md .gitignore \
  "Resources/Start Here.txt" "Resources/Open demo.html" Resources/Offline.entitlements \
  "Resources/Try It/1 Original.txt" "Resources/Try It/2 My edit.txt" "Resources/Try It/3 Next reply.txt" \
  Sources/DoOnce/*.swift Sources/DoOnceCore/*.swift Tests/DoOnceCoreTests/*.swift \
  Tools/*.swift Tools/*.sh Tools/*.cjs Tools/*.js Browser/Host.swift Browser/Bridge.swift; do
  copy_file "$item" "$source_root/companion/$item"
done
for item in "${browser_files[@]}"; do copy_file "Browser/$item" "$source_root/companion/Browser/$item"; done
for item in desktop-trials.csv web-control.json; do copy_file "../evaluation/$item" "$source_root/evaluation/$item"; done
printf '%s\n' 'Read companion/README.md for setup, privacy, demo and local build instructions.' > "$source_root/Start Here.txt"
source_zip="DoOnce-Companion-$version-source.zip"
pack_dir "$source_root" "$source_zip"
mv "$work/$binary" "$work/$source_zip" "$output/"
cd "$output"
shasum -a 256 "$binary" "$source_zip" > "DoOnce-Companion-$version-SHA256SUMS.txt"
shasum -a 256 -c "DoOnce-Companion-$version-SHA256SUMS.txt"
printf '%s\n' "$output"
