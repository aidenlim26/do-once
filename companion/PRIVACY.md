# Data on your Mac · 0.5.0

DoOnce has no account, public database, synchronisation service, AI endpoint, analytics pipeline, listening port or update server. Matching, checking and saving run locally. It neither connects to the older MCP database nor edits provider memory, custom instructions or configuration files.

**The chat provider remains a separate service.** It can see what is in its own input field, including additions before you press Send, and it receives what you submit. It may retain drafts, chats or attachments according to its own policies. A visible instruction can reveal a preference to another provider. You can delete that instruction before sending or disable the relevant integration.

## When access starts

### Chrome

Running the installer copies a local executable, an unpacked extension and a host registration. Chrome needs separate extension approval. You can restrict site access in the browser. The extension manifest (`Chrome/Extension/manifest.json` in the kit) declares three HTTPS hosts and one extension permission, `nativeMessaging`. Incognito browsing and subframes are excluded. Declarative [content scripts](https://developer.chrome.com/docs/extensions/develop/concepts/content-scripts) are available across those hosts so that a page can change to an ordinary chat without a full reload. The code checks the current route and controls before accepting a draft.

- Supported routes are `chatgpt.com/` and `/c/<id>`, `claude.ai/new` and `/chat/<id>`, and `gemini.google.com/app` and `/app/<id>`, including numbered Gemini account prefixes. The recogniser rejects other origins, nonstandard ports, login pages, shared links, settings and project routes.
- Known temporary and incognito URL flags, editor labels and toggle controls disable processing. Some sites use the same address in both modes. These heuristics can miss a redesigned or translated private mode. For sensitive work, turn off the extension and reload open tabs first. Do not treat private-mode detection as a security boundary.
- The script accepts trusted edits in one recognised foreground chat composer. It observes Enter in that editor, a matching Send click or form submission as hints. It does not record keys, prevent submission, trigger a click, paste text, intercept provider requests or import history. It uses a single visible text insertion after a pause. Unsupported rich editors can decline it. The method is browser-dependent and [deprecated](https://developer.mozilla.org/en-US/docs/Web/API/Document/execCommand).
- Prior row identities and short role labels locate the boundary. Only an exact new user echo can confirm a correction. A supported answer needs its own speaker, stable content and completion control. Switching tabs or leaving the window stops the current match. Moving into an unrelated input cancels a pending check.
- The extension uses a private [native messaging pipe](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging) to the local browser helper. The host accepts one declared extension origin. The [manifest key](https://developer.chrome.com/docs/extensions/reference/manifest/key) gives a stable ID. This is a development installation. Trust the source of the code you load. A local process running with your privileges is outside this protection.
- The helper reads the shared dictionary. It excludes custom word pairs from web matching and responses. It returns fixed guidance, outcome labels and, where supported, a corrected reply. The extension renders text in a closed shadow tree, without executing supplied HTML. The surrounding site controls the page. An overlay is not a protected display.

### Desktop

DoOnce.app only starts the desktop adapter after setup consent and macOS Accessibility access. The helper is outside App Sandbox. Accessibility is broad. The provider allowlist, process checks and composer checks are application safeguards. They do not restrict what a malicious replacement app or code running as your user could access.

- The helper checks foreground application identity, signing team, window, field owner, role and known English composer labels. It rejects generic or secure fields, other windows, search and recognised coding surfaces. It uses [Accessibility notifications](https://developer.apple.com/documentation/applicationservices/1462089-axobserveraddnotification) and timed sampling. There is no global key tap, screen capture, background clipboard reader, Finder scan or browser-history scan.
- It can read an eligible draft, look for a bounded set of message and role markers, and read the matched new user message and answer. It does not read older message bodies as examples. No provider database, attachment or image contents are opened. The host may expose incomplete, unexpected or inaccurate Accessibility information. Native private modes cannot be identified reliably. Pause desktop chat before sensitive use.
- The helper can append a visible instruction at the end of an eligible draft. It verifies the current field and reads the result back. Removing or editing the addition stops this draft's check. A read-only box may still permit a reply check. The extra follow-up option, initially off, permits at most one visible formatting request after a supported failed check. It uses fixed guidance and an empty composer. DoOnce never presses Send.
- The original reply stays unchanged. A correction can be visible to anyone looking at your screen. Only the native **Copy checked** button writes to the pasteboard, using the current-host option. Other local software and clipboard managers can still read copied text.

## Storage and retention

| What | Where and for how long |
|---|---|
| Saved choices, enabled status, origins, previously approved word pairs and revision | `~/Library/Application Support/DoOnce Companion/preferences.json` until you remove them. This is a local **plaintext** JSON file. The folder and file require owner-only permissions, 0700 and 0600. The store rejects links at its final folder/file, malformed profiles, remote volumes and stale writers. It requests exclusion from backup where supported. |
| Drafts and replies | In memory while matching the active turn. The browser expires unsent proposals after about three minutes. A desktop draft can remain in memory while the field is focused. The echo must appear within seven seconds of the observed send or clear. Tracking a reply expires after about two minutes. |
| Cards, Undo and activity | Corrected previews display for about 40 seconds. The native answer can remain available in memory for up to two minutes. The browser's undo receipt lasts about 12 seconds. Desktop Undo can last until the next change or quit. The desktop app keeps at most 24 activity entries and session counts in memory. |
| Desktop consent, selected apps, pause and optional startup | macOS app preferences and, only if selected, a [login item](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp). |
| Browser installation | `~/Library/Application Support/DoOnce Browser/` and `~/Library/Application Support/Google/Chrome/NativeMessagingHosts/local.doonce.preferences.json`. Chrome keeps its own extension settings. |

The dictionary contains no chat transcript, prompt history, provider accounts or chat identifiers. Your own approved terms can still be private. The app does not provide separate encryption or secure erasure. Normal OS backups, device management, crash reports, screen sharing and the provider's own storage are outside DoOnce's control.

## Stop, forget or remove

1. **Chrome** · Disable or remove DoOnce in `chrome://extensions` and reload open chats. Run **Chrome → Remove browser helper.command** from the kit to remove the registered helper and the DoOnce extension files. It keeps the shared preference file.
2. **Desktop** · Choose **Pause desktop chat**, or unselect providers under **Desktop apps & privacy…**. Turn off startup at login before uninstalling. Quitting the Mac helper does not disable the Chrome extension.
3. **Shared dictionary** · Use **Saved on this Mac → Forget saved preferences…** in the desktop menu and confirm. The desktop helper needs to be unpaused for this control. No Accessibility grant is required just to manage saved choices. Alternatively, close both integrations and move only the shared file above to Trash. Neither action changes past messages or other services' memory.
4. **Uninstall** · Quit the desktop helper, revoke its Accessibility grant in System Settings and move DoOnce.app to Trash. Remove older editions or the earlier connector separately if desired.

## What was audited

The release scripts verify the app and helper signatures, expected files, extension ID, site list and declared permissions. They inspect direct networking, input monitoring and process imports and reject a browser test host in the kit. These checks cannot prove the absence of every OS-level communication or future regression. See [verification](VERIFICATION.md) for test coverage and remaining gaps.
