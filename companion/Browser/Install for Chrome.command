#!/bin/bash
# User-invoked, local registration only. Chrome extension consent is separate.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
umask 077
cd "$(dirname "$0")"
support="$HOME/Library/Application Support"
base="$support/DoOnce Browser"
hosts="$support/Google/Chrome/NativeMessagingHosts"
name=local.doonce.preferences
registration="$hosts/$name.json"
origin=chrome-extension://iadibfininhciagcgbhbdnmijbdlcegb/
files=(manifest.json sites.js conversation.js activation.js content.js worker.js)

fail() { printf '%s\n' "$1" >&2; exit 1; }
[[ "$HOME" == /* && "$HOME" != / ]] || fail "Missing personal home folder."
for folder in "$support" "$base" "$base/Extension" "$support/Google" "$support/Google/Chrome" "$hosts"; do
  [[ ! -L "$folder" ]] || fail "Refusing a linked application support folder."
  mkdir -p "$folder"
  [[ -O "$folder" && -d "$folder" ]] || fail "Only personal folders are supported."
done
if [[ -e "$registration" || -L "$registration" ]]; then
  [[ -f "$registration" && ! -L "$registration" && -O "$registration" &&
    "$(plutil -extract path raw "$registration")" == "$base/DoOnceBridge" &&
    "$(plutil -extract allowed_origins.0 raw "$registration")" == "$origin" ]] ||
    fail "A different helper is already registered. No files were replaced."
fi
if [[ -n "$(ls -A "$base/Extension")" || -e "$base/DoOnceBridge" ]]; then
  [[ -f "$base/.doonce" && ! -L "$base/.doonce" && "$(cat "$base/.doonce")" == "$origin" ]] ||
    fail "The installation folder is already in use. No files were replaced."
fi
for file in DoOnceBridge "${files[@]/#/Extension/}"; do
  [[ -f "$file" && ! -L "$file" && ! -L "$base/$file" && ! -d "$base/$file" ]] ||
    fail "Check that the Chrome folder is complete and contains no links."
done
[[ ! -L "$base/.doonce" && ! -d "$base/.doonce" ]] || fail "Invalid local folder."
codesign --verify --strict ./DoOnceBridge
[[ "$(plutil -extract manifest_version raw Extension/manifest.json)" == "3" ]]
stage=$(mktemp -d "$base/.staging.XXXXXX")
pending=$(mktemp "$hosts/.doonce.XXXXXX")
trap 'rm -rf "$stage"; rm -f "$pending"' EXIT
mkdir "$stage/Extension"
for file in "${files[@]}"; do
  install -m 600 "Extension/$file" "$stage/Extension/$file"
done
install -m 700 DoOnceBridge "$stage/DoOnceBridge"
codesign --verify --strict "$stage/DoOnceBridge"
printf '%s\n' "$origin" > "$stage/.doonce"
printf '{"name":"%s","description":"DoOnce local preferences","type":"stdio","allowed_origins":["%s"]}\n' "$name" "$origin" > "$pending"
plutil -insert path -string "$base/DoOnceBridge" -o "$pending" "$pending"
plutil -convert json "$pending"
for file in .doonce DoOnceBridge "${files[@]/#/Extension/}"; do
  mv -f "$stage/$file" "$base/$file"
done
mv -f "$pending" "$registration"
printf '\n%s\n' "Installed the local helper. Finish once in Chrome."
printf '%s\n' '1. Go to chrome://extensions and turn on Developer mode.' \
  '2. Choose Load unpacked and select the Extension folder below.' \
  '3. Reload any open chats. Send a preference in a normal chat to teach DoOnce.' \
  '   On an update, click Reload on the existing extension instead.'
printf '\n%s\n' "$base/Extension"
if [[ -t 1 ]]; then open -R "$base/Extension"; fi
