#!/bin/bash
# Build-time checks on the exact helper, registration scripts and extension
# copied into a distribution. This does not start a browser or install anything.
set -euo pipefail
kit=$(cd "$1" && pwd -P)
cd "$(dirname "$0")/.."
host="$kit/DoOnceBridge"
[[ -x "$host" && -x "$kit/Install for Chrome.command" && -x "$kit/Remove browser helper.command" ]]
[[ -z "$(find "$kit" -type l -print)" ]]
codesign --verify --strict "$host"
if LC_ALL=C grep -aq 'DOONCE_FIXTURE_FOLDER' "$host"; then
  echo "Test-only host in distribution." >&2; exit 1
fi
imports=$(nm -u "$host")
links=$(otool -L "$host")
if grep -Eq 'NSPasteboard|NSWorkspace|URLSession|NSURLConnection|CFHTTP|CFSocket|NWConnection|WKWebView|_AXUIElement|_AXObserver|CGEvent|_socket$|_connect$|_sendto$|_bind$|_listen$|_getaddrinfo$|_curl_|_popen$|_posix_spawn$' <<< "$imports"; then exit 1; fi
if grep -Eiq 'Network\.framework|WebKit\.framework|libcurl|CFNetwork\.framework|AppKit\.framework' <<< "$links"; then exit 1; fi
for file in "$kit/"*.command; do
  bash -n "$file"
  cmp "$file" "Browser/$(basename "$file")"
done
for file in "$kit/Extension/"*; do
  cmp "$file" "Browser/Extension/$(basename "$file")"
done
python3 -B - "$kit" <<'PY'
import base64, hashlib, json, pathlib, re, sys
kit = pathlib.Path(sys.argv[1])
assert {p.name for p in kit.iterdir()} == {
    "DoOnceBridge", "Extension", "Install for Chrome.command", "Remove browser helper.command"}
ext = kit / "Extension"
manifest = json.loads((ext / "manifest.json").read_text())
assert manifest["manifest_version"] == 3 and manifest["version"] == "0.5.0"
assert set(manifest) == {"manifest_version","version","name","description","key","permissions",
                         "incognito","background","content_scripts","content_security_policy"}
assert manifest["permissions"] == ["nativeMessaging"] and manifest["incognito"] == "not_allowed"
assert manifest["background"] == {"service_worker":"worker.js"}
assert "connect-src 'none'" in manifest["content_security_policy"]["extension_pages"]
assert len(manifest["content_scripts"]) == 1
content, = manifest["content_scripts"]
assert set(content) == {"js","matches","run_at"}
assert content["matches"] == ["https://chatgpt.com/*","https://claude.ai/*","https://gemini.google.com/*"]
assert content["js"] == ["sites.js","conversation.js","activation.js","content.js"]
assert {p.name for p in ext.iterdir()} == {"manifest.json","worker.js",*content["js"]}
key = hashlib.sha256(base64.b64decode(manifest["key"], validate=True)).hexdigest()[:32]
identity = "chrome-extension://" + "".join("abcdefghijklmnop"[int(x,16)] for x in key) + "/"
for p in [*kit.glob("*.command"),pathlib.Path("Browser/Host.swift")]:
    assert identity in p.read_text()
assert identity.encode() in (kit/"DoOnceBridge").read_bytes()
for path in ext.glob("*.js"):
    assert not re.search(r"XMLHttpRequest|\bfetch\s*\(|\bWebSocket|sendBeacon|innerHTML|clipboard\.|preventDefault|\.submit\(|\.click\(|console\.|localStorage|sessionStorage|indexedDB|chrome\.storage", path.read_text())
PY
echo "PASS · Chrome payload, signature, origin, permissions, source match and direct import checks"
