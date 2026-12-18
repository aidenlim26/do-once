#!/bin/bash
# Distribution is an explicit allowlist. No git folder, local preferences,
# development caches, logs or client data belong in a release.
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$(cat .build/apps/stage.txt)
output="$PWD/../dist"
work=$(mktemp -d "${TMPDIR:-/tmp}/DoOncePackages.XXXXXXXX")
mkdir -p "$output"
version=0.3.1
cpu=$(uname -m)
Tools/audit.sh "$stage"
examples=("1 Original.txt" "2 My edit.txt" "3 Next reply.txt")
copy_file() {
  [[ -f "$1" && ! -L "$1" ]] || { echo "Expected regular file: $1" >&2; exit 1; }
  mkdir -p "$(dirname "$2")"
  ditto --norsrc --noextattr "$1" "$2"
}
copy_examples() {
  for fixture in "${examples[@]}"; do
    copy_file "Resources/Try It/$fixture" "$1/Try It/$fixture"
  done
}
archives=()
for mode in Offline Companion; do
  name=DoOnce
  if [[ "$mode" == Offline ]]; then name="DoOnce Offline"; fi
  folder="$work/$name $version"
  mkdir -p "$folder"
  ditto --norsrc --noextattr "$stage/$name.app" "$folder/$name.app"
  [[ "$(plutil -extract CFBundleShortVersionString raw "$folder/$name.app/Contents/Info.plist")" == "$version" ]]
  copy_file "Resources/Start Here.txt" "$folder/Start Here.txt"
  copy_examples "$folder"
  for guide in README.md PRIVACY.md VERIFICATION.md; do
    copy_file "$guide" "$folder/$guide"
  done
  codesign --verify --strict "$folder/$name.app"
  archive="DoOnce-$mode-$version-macOS-$cpu.zip"
  ditto -c -k --norsrc --noextattr --keepParent "$folder" "$work/$archive"
  mv "$work/$archive" "$output/$archive"
  archives+=("$archive")
done
source_root="$work/DoOnce $version Source"
mkdir -p "$source_root/companion" "$source_root/evaluation"
for item in Package.swift README.md PRIVACY.md VERIFICATION.md .gitignore \
  "Resources/Start Here.txt" Resources/Offline.entitlements \
  Sources/DoOnce/*.swift Sources/DoOnceCore/*.swift Tests/DoOnceCoreTests/*.swift Tools/*.swift Tools/*.sh; do
  copy_file "$item" "$source_root/companion/$item"
done
copy_examples "$source_root/companion/Resources"
for item in desktop-trials.csv web-control.json; do
  copy_file "../evaluation/$item" "$source_root/evaluation/$item"
done
printf '%s\n' 'Read companion/README.md for installation, privacy, demo and offline build instructions.' > "$source_root/Start Here.txt"
archive="DoOnce-Companion-$version-source.zip"
ditto -c -k --norsrc --noextattr --keepParent "$source_root" "$work/$archive"
mv "$work/$archive" "$output/$archive"
archives+=("$archive")
cd "$output"
for item in "${archives[@]}"; do
  unzip -tq "$item"
  if unzip -Z1 "$item" | grep -E '(^|/)(\.git|\.build|preferences\.json|.*\.sqlite|.*\.log|\.DS_Store|\.\.|__MACOSX)(/|$)'; then
    echo "Unexpected private or generated data in archive" >&2; exit 1
  fi
done
shasum -a 256 "${archives[@]}" > "DoOnce-Companion-$version-SHA256SUMS.txt"
shasum -a 256 -c "DoOnce-Companion-$version-SHA256SUMS.txt"
printf '%s\n' "$output"
