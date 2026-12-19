#!/bin/bash
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
support="$HOME/Library/Application Support"
base="$support/DoOnce Browser"
hosts="$support/Google/Chrome/NativeMessagingHosts"
file="$hosts/local.doonce.preferences.json"
origin=chrome-extension://iadibfininhciagcgbhbdnmijbdlcegb/
for directory in "$support" "$base" "$base/Extension" "$support/Google" "$support/Google/Chrome" "$hosts"; do
  [[ ! -L "$directory" ]] || { echo "Unexpected link. Stopped."; exit 1; }
done
[[ -O "$base" && -f "$base/.doonce" && ! -L "$base/.doonce" && "$(cat "$base/.doonce")" == "$origin" ]] ||
  { echo "Could not identify your DoOnce installation. Nothing removed."; exit 1; }
if [[ -e "$file" || -L "$file" ]]; then
  [[ -f "$file" && ! -L "$file" && -O "$file" && "$(plutil -extract path raw "$file")" == "$base/DoOnceBridge" &&
    "$(plutil -extract allowed_origins.0 raw "$file")" == "$origin" ]] ||
    { echo "A different helper is registered. Nothing removed."; exit 1; }
  rm "$file"
fi
for item in manifest.json sites.js conversation.js activation.js content.js worker.js; do
  rm -f "$base/Extension/$item"
done
rm -f "$base/DoOnceBridge" "$base/.doonce"
rmdir "$base/Extension" "$base" 2>/dev/null || true
echo "Removed the helper. Remove DoOnce from chrome://extensions too. Your shared dictionary is unchanged."
