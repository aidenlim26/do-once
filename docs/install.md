# Install and use DoOnce 0.2.0

This page covers the 0.2 MCP connector. See the [0.3 Mac companion guide](../companion/README.md) for the standalone apps.

## Local requirements

Use an Apple Silicon Mac. The tested host environment is macOS 27.0.1. Both packages look for the Python.org macOS universal2 **3.13** framework at the absolute path below. Homebrew, the development venv and a shell alias do not satisfy that launcher. The kit contains the remaining production dependencies. No downloads happen at first use.

```sh
/Library/Frameworks/Python.framework/Versions/3.13/bin/python3 -I -S -B -V
```

If missing, use a trusted [Python.org macOS installer](https://www.python.org/downloads/macos/) for 3.13. Inspect the package and follow local trust policies. Both adapters are unsigned and unreviewed. Do not bypass a blocked installation.

From the distribution folder, verify the four files using the supplied sums. A checksum checks integrity against the local list, not publisher identity.

```sh
shasum -a 256 -c SHA256SUMS
unzip -q DoOnce-0.2.0-macOS-arm64.zip
cd DoOnce-0.2.0
/bin/sh ./doonce smoke
/bin/sh ./doonce demo
```

Smoke and demo leave no host configuration behind. `doctor` reports the local installation ID and opens or creates the normal database. Run it only in the intended profile.

## Check activation after installation

Use the [two guided tests](attribution.md) in the unpacked kit. **Check Activity.command** opens a timed capture of tool metadata. **Blind Test.command** uses disposable hidden preferences to test retrieval. The launchers write a timestamped HTML report beside the kit and open it in the default browser. Use the Terminal commands in the guide if you prefer a different output location. ChatGPT web cannot launch this local server.

For an existing 0.1.0 installation, rebuild the local catalog in a **new** folder with the 0.2.0 kit. Back up the old plugin folder, replace just its contents with the new catalog's `plugins/doonce` contents, and refresh or reinstall the local plugin through the desktop app. Keep any other marketplace entries and never edit the host cache. For Claude, use the new extension file. Restart and verify the reported adapter version in a capture before testing. The SQLite schema is unchanged.

## Claude Desktop Chat · experimental

Use the direct `DoOnce-0.2.0-Claude.mcpb`. In Claude Desktop, go to Settings → Desktop app → Manage beside Extensions → Advanced settings → Install Extension. Choose the file and review permissions. Older builds may use Settings → Extensions. A managed account can restrict custom extensions. See [Anthropic's instructions](https://support.claude.com/en/articles/10949351-getting-started-with-local-mcp-servers-on-claude-desktop).

Open a new ordinary Chat. Check whether DoOnce is available. A plugin referencing a local server follows [different mode restrictions](https://support.claude.com/en/articles/11725091-when-to-use-desktop-and-web-connectors). Do not count a test in another mode.

## ChatGPT Desktop Chat · experimental

The ZIP contains root `plugin.json`, `mcp.json`, a skill and the Python server. Local stdio runs only in [locally executed threads](https://developers.openai.com/plugins/deploy/desktop-only). An account may have no compatible ordinary Chat surface. [OpenAI documents personal local marketplaces](https://developers.openai.com/plugins/build/plugins) for supported desktop clients. This is a local discovery experiment. It does not establish ordinary Chat support.

On an authorised, clean test profile, this command prepares the catalog in a new directory. It makes no changes to the host.

```sh
/bin/sh ./doonce catalog "$PWD/DoOnce catalog"
```

For a **fresh test profile with no personal catalog**, the following opt-in setup copies only the plugin and its catalog. It leaves the actual install and permission decisions in the app. Skip these commands if you already have a catalog. Have the profile owner merge the single plugin entry with relative path `./plugins/doonce` into the existing catalog, preserving all existing entries. The personal marketplace root is the home directory.

```sh
(
  set -eu
  test ! -e "$HOME/.agents/plugins/marketplace.json"
  test ! -e "$HOME/plugins/doonce"
  mkdir -p "$HOME/plugins" "$HOME/.agents/plugins"
  cp -R "$PWD/DoOnce catalog/plugins/doonce" "$HOME/plugins/doonce"
  cp -n "$PWD/DoOnce catalog/.agents/plugins/marketplace.json" "$HOME/.agents/plugins/marketplace.json"
)
```

Restart ChatGPT Desktop, inspect Plugins for the local DoOnce entry, install if offered and review the tool permissions. Check a fresh ordinary Chat. If the plugin appears only in Codex or Work, record ordinary Chat as unavailable on that build. No project instructions, tunnel, web upload or directory submission is required by the software.

## Verify installation separately from activation

1. Record app build, plan, account policy, local execution and native memory state on an approved synthetic profile. Compare the installation ID in the local `doctor` output and both tools' recall receipts. Different IDs mean separate stores.
2. Ask each app explicitly to use DoOnce to recall marking preferences. Count this as a setup diagnostic only. Use receipt evidence. A verbal answer alone cannot establish access.
3. If approved for the test, use `/bin/sh ./doonce trace on` to capture tool names, timestamps, result codes and revisions. The local trace never establishes the final answer. Turn it off with `/bin/sh ./doonce trace off`. See [data handling](privacy.md).
4. Start fresh ordinary chats and run the [trial protocol](../evaluation/README.md). Never include a tool name during natural probes. If either host cannot see tools, stop that direction and record the blocker. Do not fill unrun rows with failures or successes.

## Local controls

These examples run inside the unpacked kit. Test commands in a disposable shell with a fresh store first. Real clients use the per-user location by default. No scope picker or manual call is part of the intended ordinary save flow.

```sh
export DOONCE_TEST_DIR="$(mktemp -d)/isolated"
sh ./doonce doctor
sh ./doonce set "Put the score first"
sh ./doonce recall marking
sh ./doonce set "Put the score last" --expected '{"mark.order":1}'
sh ./doonce list
sh ./doonce explain mark.order
sh ./doonce pause mark.order 2
sh ./doonce resume mark.order 3
sh ./doonce undo mark.order 4
sh ./doonce export "$DOONCE_TEST_DIR/preferences.json"
sh ./doonce forget mark.order 5
sh ./doonce names --date iso -- "4 Dec 2026 - Report.pdf"
unset DOONCE_TEST_DIR
```

Revisions are store-wide. Read the current revision before changing an existing key. Undo creates a new revision with the previous value and pause state. It can undo a pause or a resume. Forget is permanent inside the store. The exported JSON is a separate private snapshot. For offline learner feedback use `sh ./doonce feedback KEY REVISION LABEL "short synthetic phrase" REQUEST_ID`. Supported labels are relevant, irrelevant, correction and rejected.

## File access and delivery

Use a dedicated local folder you own. Inspect [delivery.json](../examples/delivery.json) first. It binds one UTF-8 CSV, a single presentation, at least one PDF, paths, archive name and byte limit. Only those named inputs are read. An inaccessible remote attachment cannot be inspected. The following commands create a synthetic folder with a deliberately stale presentation.

```sh
sh ./doonce fixtures "$PWD/Local sample"
sh ./doonce stage "$PWD/Local sample"
```

The returned selection ID authorises checks on the listed files. Keep it private. Supply it to the chat only if you want that provider to see the resulting evidence. Use `sh ./doonce revoke ID` to end access. The connector cannot create grants via MCP.

For an actual export, explicitly stage a reviewed folder with `sh ./doonce stage "/path/to/selected folder" --allow-export`. A selection stays valid for updated file contents under those same names. A changed manifest needs a new grant. Optional `--denominator visits` or `--decimals 2` applies only to that selection. Otherwise an active preference wins over the manifest's formula default. Explicit file exclusions always apply.

```sh
sh ./doonce conversion ID
sh ./doonce preview ID
sh ./doonce zip ID PREVIEW_DIGEST
sh ./doonce audit ID
sh ./doonce revoke ID
```

Replace ID and PREVIEW_DIGEST with the actual receipt fields. A failed preview has no digest. Repair a copy and recheck before export. The ZIP appears in the selected directory. No original is renamed or overwritten. DoOnce cannot inspect hidden content in permitted documents. Check sensitivity yourself before sharing.

## Troubleshooting

| Symptom | Action |
|---|---|
| Missing framework, wrong architecture or import error | Verify the absolute interpreter path and run smoke. Rebuild on a matching Apple Silicon Mac. |
| Tools missing | Check installation, trust policy, account and thread mode. Restart the app. Record unsupported or untested if the ordinary picker lacks the tool. |
| Different IDs | Compare the user account, sandbox and data root. Do not weaken permissions or copy personal databases. |
| No spontaneous calls | Check trace and available tool cards. Explicit invocation earns no activation credit. |
| Conflict or spent ID | Read current state. Use a new ID only for a genuinely new action. Reuse an ID on transport retries. |
| Store busy or unavailable | Retry with the same ID, check free space and ownership. Keep the last valid database. Do not reset it to clear an error. |
| Unreadable slide or missing selection | Use exact selectable text and a single matching month. Restage locally if access was revoked. |
| Stale preview or destination exists | Review new evidence and choose a fresh destination. DoOnce never replaces a ZIP. |

## Upgrade and uninstall

Keep the same OS user. Disable the old adapter in each client, replace the package through its original installation route and restart. The database is outside the install folder. Confirm the same installation ID and revisions. Back up any required preferences first. Newer database versions fail closed.

Remove DoOnce from Claude Extensions and ChatGPT Plugins. Remove only its personal catalog entry and the matching plugin directory if you created them. Keep any other entries. Remove the unpacked kit separately. **These steps retain preferences.** To remove local data, quit both clients, verify the data location with `doctor`, then use Finder → Go to Folder to move only `~/Library/Application Support/DoOnce` to Trash. This removes selections, diagnostics and all preferences. Remove any exported JSON, demonstration folders, archives and backups separately if desired.
