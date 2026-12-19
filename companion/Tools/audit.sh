#!/bin/bash
# An allowlist for artifacts and entitlements, plus a tripwire for direct networking,
# web views, input monitoring, subprocesses, or cross-app code in the sandbox.
# A static audit is not a proof about every OS framework or future revision.
set -euo pipefail
cd "$(dirname "$0")/.."
stage=${1:-$(cat .build/apps/stage.txt)}
if grep -En 'URLSession|NSURLConnection|NWConnection|NWListener|WebKit|WKWebView|import Network|import CFNetwork|CGEventTap|CGEvent\.tapCreate|NSEvent\.addGlobalMonitor|Process\(|\.launchPath|\.launchApplication|dlopen\(|https?://[^/"]' Sources/*/*.swift; then
  echo "Review unexpected app capability above." >&2
  exit 1
fi
for name in 'DoOnce Offline' 'DoOnce'; do
  app="$stage/$name.app"
  binary="$app/Contents/MacOS/DoOnce"
  codesign --verify --strict "$app"
  plist="$app/Contents/Info.plist"
  plutil -lint "$plist"
  # Only the legacy sandboxed editor offers manual services.
  if [[ "$name" == 'DoOnce Offline' ]]; then
    for pair in '0 reply' '1 request' '2 edit'; do
      index=${pair%% *}
      kind=${pair#* }
      [[ "$(plutil -extract NSServices.$index.NSUserData raw "$plist")" == "$kind" ]]
      [[ "$(plutil -extract NSServices.$index.NSMessage raw "$plist")" == reviewSelection ]]
      [[ "$(plutil -extract NSServices.$index.NSPortName raw "$plist")" == "$name" ]]
    done
  else
    [[ "$(plutil -extract LSUIElement raw "$plist")" == true ]]
    if plutil -extract NSServices xml1 -o - "$plist" >/dev/null 2>&1; then exit 1; fi
  fi
  if plutil -extract NSServices.3 xml1 -o - "$plist" >/dev/null 2>&1 || \
      plutil -p "$plist" | grep -Eq 'NSReturnTypes|CFBundleURLTypes|NSAppleEventsUsageDescription'; then
    echo "Unexpected external interface" >&2
    exit 1
  fi
  [[ -x "$binary" && -f "$app/Contents/Resources/DoOnce.icns" ]]
  if [[ -n "$(find "$app" -type l -print)" ]]; then echo "Unexpected link" >&2; exit 1; fi
  if [[ -n "$(find "$app" -type f ! -name Info.plist ! -name DoOnce.icns ! -name DoOnce ! -name CodeResources -print)" ]]; then
    echo "Unexpected app payload" >&2; exit 1
  fi
  entitlements=$(codesign -d --entitlements - --xml "$app" 2>/dev/null || true)
  imports=$(nm -u "$binary")
  links=$(otool -L "$binary")
  if grep -Eiq 'network\.(client|server)|automation\.apple-events|files\.user-selected|icloud|keychain-access-groups' <<< "$entitlements"; then exit 1; fi
  if grep -Eq 'URLSession|NSURLConnection|CFHTTP|CFSocket|NWConnection|WKWebView|CGEventTap|CGEventPost|_socket$|_connect$|_sendto$|_bind$|_listen$|_getaddrinfo$|_curl_|_popen$|_posix_spawn$' <<< "$imports"; then exit 1; fi
  if grep -Eiq 'Network\.framework|WebKit\.framework|libcurl|CFNetwork\.framework' <<< "$links"; then exit 1; fi
  if [[ "$name" == 'DoOnce Offline' ]]; then
    json=$(printf '%s' "$entitlements" | plutil -convert json -o - -- -)
    [[ "$json" == '{"com.apple.security.app-sandbox":true}' ]]
    if grep -Eq '_AXUIElement|_AXIsProcessTrusted|_AXObserver' <<< "$imports"; then exit 1; fi
    echo "Offline: App Sandbox only. No AX consumer or direct network imports."
  else
    grep -q '_AXIsProcessTrusted' <<< "$imports"
    echo "Companion: AX consumer present. No direct network imports. Not sandboxed."
  fi
done
