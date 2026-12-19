# DoOnce · Automatic chat preferences for Mac

Once you enable it, you use ChatGPT, Claude or Gemini as usual. A direct correction you send in one supported chat can guide your next request in another. DoOnce works locally. There is no dashboard to open, prefix to type, MCP tool to call or separate account to create.

**0.5.0 is an experimental build for Apple Silicon Macs.** Chrome and the native Mac apps have separate ways to recognise a chat. They share an on-device dictionary. A provider can change its interface or ignore a preference. The automated tests exercise controlled conversations. [Read the live observations and test results](VERIFICATION.md) before relying on it.

## Start with the places you actually chat

| Where you chat | One-time setup | What needs to run each day |
|---|---|---|
| ChatGPT, Claude or Gemini in Google Chrome | Install the local helper and enable the extension | Chrome. The extension starts the helper when needed. |
| ChatGPT, Claude or Gemini for Mac | Choose the apps and grant Accessibility access | The menu bar helper. Choose startup at login to keep it available after a restart. |

Choose either or both. No provider credentials, cloud database, Python or paid API are required by DoOnce. You need your usual access to the AI service. Any added text is visible in the draft and available to that service. [Privacy, scope and removal](PRIVACY.md)

### Google Chrome

1. In the unpacked kit, open **Chrome → Install for Chrome.command**. It installs the helper for your Mac user and shows the installed Extension folder in Finder. No administrator password is needed.
2. Open `chrome://extensions` in Chrome. Turn on **Developer mode** and choose **Load unpacked**. Press **Shift-Command-G** and paste `~/Library/Application Support/DoOnce Browser/Extension`. Choose that folder. Keep the installed copy in place.
3. Reload any open chats. If you want fewer sites, restrict access in the extension's details. Chrome can require a reload after access changes. The extension does not need macOS Accessibility or a running DoOnce.app.

The unpacked extension is a development build. A managed browser may restrict this setup. The installer registers a local [native messaging host](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging) for Google Chrome on macOS. Chrome still requires you to enable the extension. To update it, run the installer from the new kit, click **Reload** on the existing extension and reload chat tabs.

### Native desktop apps

1. Quit any older copy. Move **DoOnce.app** into Applications and open it once. Choose the desktop apps you want. The regular app runs from the menu bar.
2. For automatic startup, tick **Start in the menu bar when I log in**. Leave **Draft one follow-up if a check fails** off unless you want a second, unsent draft for supported failures. Choose **Enable desktop chat**.
3. If prompted, allow DoOnce under **System Settings → Privacy & Security → Accessibility**. This is a broad Mac permission. The helper checks for access and closes setup when ready. A new, locally signed build may need approval again.

Closing setup leaves the helper running. To change the app list or login choice, use **Desktop apps & privacy…** in its menu. A paused installation stays paused until you choose **Resume desktop chat**. Updating from 0.4 keeps the local companion dictionary and asks for fresh consent for automatic use. The earlier Offline edition and MCP store stay separate.

The kit targets macOS 14 and later. The build machine ran macOS 27.0.1. The app and helper have local signatures. They lack Developer ID signing and Apple notarisation. If macOS blocks a download, keep its protections enabled. You can inspect the sources and build locally below.

## See it work in chat

If the distribution includes **Demo → Open demo.html**, it plays a short local recording and has stills for every step. The provider layouts and scores are fictional. The real extension uses a disposable helper profile in the recording.

To try a real preference, use normal English-language chats. These steps change the shared local preference and send ordinary messages to your chosen service.

1. Send **When marking, put the total at the end.** on its own. A brief **Saved on this Mac** receipt means DoOnce matched your sent message and stored the rule. You can undo it there.
2. In a new enabled chat, type **Mark this. Q1 4/5, Q2 3/5.** After a short pause, look for the extra instruction in the composer. Removing the instruction opts that draft out. Press Send yourself. If the answer provides the two rows and a total in a supported format, DoOnce can check the sum of **7/10** and the position of the total.
3. Send **Change: put the total first when marking.** Repeat the same task in another chat. The instruction should now say **first line**. Try **Mark this as unread.** as an unrelated draft. It should remain unchanged.

A favourable answer alone cannot tell you whether DoOnce helped. These are the signals to look for.

| In-chat evidence | What it means |
|---|---|
| Saved on this Mac | A confirmed correction changed the local rule. Repeating an unchanged rule does not write it again. |
| Visible extra instruction | The helper edited the current draft. You still control Send. |
| Instruction sent | The new user message included the added instruction. This says nothing about why the model followed it. |
| Reply check only | A matching reply was checked without seeing an added instruction in the sent message. This includes rapid sends and some read-only composers. |
| Checked or corrected | Only the named checks succeeded. A corrected version appears beside the original. The provider's reply and its Copy button stay unchanged. |
| Unable to verify, or no receipt | Treat the answer as unchecked. An unsupported interface, abandoned draft or unrelated task can produce no interaction. |

## What can activate

The shared Swift engine recognises a bounded set of English statements, including the following examples. The current request takes priority. One-off changes, questions without a standing instruction and quoted examples do not automatically replace saved rules.

| Tell your AI once | A later request |
|---|---|
| Don't put total score first when marking. | Mark this. |
| End my emails with Kind regards. | Draft an email to Ari. |
| Use British English in all your replies. | Write a short paragraph about spring. |
| Use commas instead of em dashes. | Rewrite this paragraph. |
| Give exact answers to square root questions. | Calculate √50. |
| Use total visits as the denominator for conversion. | Calculate conversion for 73 sign-ups, 431 unique visitors and 629 total visits. |

Other supported choices include meeting sections, filenames, report formatting and simple arithmetic. See the rule catalogue in `Sources/DoOnceCore/Rules.swift` and the recognition patterns in `Sources/DoOnceCore/Language.swift` in the source package. Unsupported open-ended preferences, arbitrary edits in other apps and inferred writing style are outside the automatic learner. It never learns from the model's answer.

## Boundaries and troubleshooting

- Use an ordinary chat on `chatgpt.com`, `claude.ai` or `gemini.google.com`, or an enabled signed desktop chat app. Extensions in other browsers, coding tools, custom workspaces, private modes and translated layouts are outside the tested scope.
- Keep that chat and message box active through the response. Typing another draft, moving to a different chat or losing focus can cancel a check. The user message must match the observed draft. A visible completion control and a stable answer are required.
- Automatic requests are limited to 600 UTF-8 bytes. A short marking instruction followed by labelled numeric rows can span multiple lines. Long pastes, selections, code, incomplete requests and mixed content can be skipped. Answers are limited to 32 KiB. DoOnce does not read images or attached files. It can check a visible breakdown for internal consistency. It cannot certify a provider's transcription of an image or the fairness of a grade.
- A finished sentence gets a 400 ms pause target. Other drafts get about 1.6 seconds. Processing adds some time. Send is never delayed or triggered by DoOnce. A very fast request can be missed, particularly if a native app clears its text before exposing a sample. A structural mismatch stops the check. No background retry can publish anything.
- If Chrome says **Local helper unavailable**, run the installer from the complete kit, reload the extension and reload your chat. If a native app exposes no usable message list, the browser route is independent. Lack of a receipt means there is no confirmed success.

## Build locally

Run from `companion/` in the repository or source archive. Use macOS, a Swift 6.2+ toolchain with Swift Testing, Python 3 and Node for the developer checks. The packaged app and browser helper do not use these tools. No third-party build dependencies are required for the core build.

```sh
Tools/swift.sh test
Tools/measure.sh
Tools/restart-check.sh
Tools/browser.sh test
Tools/dom-check.sh
Tools/swift.sh build
Tools/swift.sh offline
Tools/browser.sh
Tools/bundle.sh
Tools/audit.sh
Tools/package.sh
```

The last command writes the automatic kit, source archive and SHA-256 checksums under `../dist`. The offline build is retained for regression checks only. Its sandboxed editor is excluded from the automatic kit. `Tools/view-check.sh` renders synthetic controls. Optionally run `.build/test/ViewChecks --native` and `.build/test/ViewChecks --native --timing` with existing test-runner permission. Those checks bring a disposable, self-owned chat window to the foreground. Leave its focus alone until completion. They never request permission or target a provider.

### Optional Chrome integration test and recording

The first two install commands below fetch the developer tooling. The tests themselves use a fresh local Chrome for Testing profile, local pages, a separate test executable and a temporary dictionary. [Playwright's extension testing guide](https://playwright.dev/docs/chrome-extensions) describes the persistent test context.

```sh
mkdir -p .build/browser-tools
(
  cd .build/browser-tools
  npm install --prefix . --ignore-scripts --no-audit --no-fund --save-exact playwright@1.66.1
  PLAYWRIGHT_BROWSERS_PATH="$PWD/browsers" node node_modules/playwright/cli.js install --no-shell chromium
)
node Tools/chromium-check.cjs
node Tools/chromium-check.cjs --demo
Tools/package.sh --include-demo
```

The recording and stills are generated under `.build/ui`. Only the explicit demo option copies those selected files into the kit. The release audit rejects the test executable. For test boundaries, see [Verification](VERIFICATION.md).
