#!/bin/bash
# Real installer, isolated home directory. No browser or user account changes.
set -euo pipefail
source_dir=${1:-}
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/DoOnceInstall.XXXXXX")
trap 'rm -rf "$work"' EXIT
work=$(cd "$work" && pwd -P)
kit="$work/Kit"
mkdir -p "$kit"
if [[ -z "$source_dir" ]]; then
  cp Browser/*.command .build/build/DoOnceBridge "$kit/"
  cp -R Browser/Extension "$kit/"
else
  ditto "$source_dir" "$kit"
fi
cd "$kit"
export HOME="$work/Isolated Home"
mkdir "$HOME"
support="$HOME/Library/Application Support"
base="$support/DoOnce Browser"
manifest="$support/Google/Chrome/NativeMessagingHosts/local.doonce.preferences.json"
origin=chrome-extension://iadibfininhciagcgbhbdnmijbdlcegb/
for pass in install upgrade; do
  "./Install for Chrome.command" > "$work/installer-output.txt"
  [[ -x "$base/DoOnceBridge" && "$(stat -f %Lp "$base")" == "700" ]]
  cmp ./DoOnceBridge "$base/DoOnceBridge"
  diff -r Extension "$base/Extension"
  codesign --verify --strict "$base/DoOnceBridge"
  [[ "$(plutil -extract name raw "$manifest")" == local.doonce.preferences ]]
  [[ "$(plutil -extract type raw "$manifest")" == stdio ]]
  [[ "$(plutil -extract path raw "$manifest")" == "$base/DoOnceBridge" ]]
  [[ "$(plutil -extract allowed_origins.0 raw "$manifest")" == "$origin" ]]
  python3 -B -c 'import json,sys; v=json.load(open(sys.argv[1]));assert v["allowed_origins"]==[sys.argv[2]]' "$manifest" "$origin"
  [[ ! -e "$support/DoOnce Companion" ]]
  echo "PASS · isolated $pass"
done
mkdir "$support/DoOnce Companion"
touch "$support/DoOnce Companion/retain" "$base/Extension/user-file"
cp "$manifest" "$work/expected"
plutil -replace path -string "/unrelated" "$manifest"
if "./Install for Chrome.command" > "$work/negative" 2>&1; then exit 1; fi
if "./Remove browser helper.command" >> "$work/negative" 2>&1; then exit 1; fi
[[ "$(plutil -extract path raw "$manifest")" == /unrelated ]]
cp "$work/expected" "$manifest"
"./Remove browser helper.command" >> "$work/installer-output.txt"
[[ ! -e "$manifest" && ! -e "$base/DoOnceBridge" && -f "$base/Extension/user-file" ]]
[[ -f "$support/DoOnce Companion/retain" ]]
mv "$base/Extension" "$work/kept"
ln -s "$work/kept" "$base/Extension"
if "./Install for Chrome.command" > "$work/negative" 2>&1; then exit 1; fi
[[ -f "$work/kept/user-file" && ! -e "$work/kept/content.js" ]]
echo "PASS · refuse conflict and link, scoped removal preserves local data"
