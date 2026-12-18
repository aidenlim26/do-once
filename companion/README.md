# DoOnce for Mac · 0.3.1

DoOnce keeps a small dictionary of corrections on one Mac. It applies them to the next relevant plain-text reply, recalculates supported figures, and checks the result again before offering a checked copy. The same dictionary serves replies from different AI apps in that edition.

**Choose DoOnce Offline for maximum isolation.** It runs in [Apple’s App Sandbox](https://developer.apple.com/documentation/xcode/configuring-the-macos-app-sandbox) with neither network entitlement. The other edition adds experimental support for preparing native chat drafts. Both have a menu bar icon and a side-by-side editor.

## Choose one download

| | DoOnce Offline | DoOnce |
|---|---|---|
| Local dictionary, edit learning and checked copy | Yes | Yes |
| Input from any provider | Paste, selected-text service or explicit clipboard action | Same |
| Background clipboard or keyboard monitoring | None | None |
| Code for other apps’ message boxes | Excluded at compile time | Optional, off by default |
| macOS network restrictions | App Sandbox, no network client or server | Outside App Sandbox. No networking code in this build |
| Accounts, server, cloud storage, telemetry, remote model, Python or MCP required | None | None |

The editions use different stores. Installing both does not synchronize their preferences. The 0.2 MCP connector has its own data and installation. The companion does not connect to it.

## Install

1. On an Apple Silicon Mac with macOS 14 or later, unzip one download, move the app into Applications and open it. Quit any earlier copy of that edition before upgrading. Keep only one unzipped version of each edition so macOS can find its Services. The development build was tested on macOS 27.0.1. Earlier systems are deployment targets and remain untested.
2. Open **Try a demo** in **Check a reply**. Each demo lives in memory. **Exit demo** discards that dictionary. Explicit Copy actions still write to your clipboard.
3. To keep your own rule, enter `Put the total last when marking.` in **Your request**. Choose **Save preference**. You can also select exact rules in **Dictionary**.

The local preview has an ad-hoc code signature. It has no Developer ID signature or Apple notarization. A Mac can reject an internet download. Leave macOS protections in place. You can build from source below. For broader distribution the publisher should sign with Developer ID, notarize and staple the release. [Apple’s distribution guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution/).

## See exactly what changed

The **Original reply** stays on the left. DoOnce checks the right-hand version. Try the following synthetic values.

```text
Total: 17.5/20 (87.5%)
Q1 4/5
Q2 2.5/4
Q3 6/8
Q4 3/3
Feedback: Review Q2 and Q3.
```

With **Total last**, the final line becomes `Total: 15.5/20 (77.5%)`. Move that line to the beginning in the right-hand editor. A recognised edit offers **Learn & copy** or **Copy once**. Clear the open text and paste the original again to see the new order. **Undo learning**, a rule’s switch, and its trash button let you reverse, pause and forget.

**Try a demo → Conversion rate** is a test of attribution. Keep the input and the provider-style reply `16.9%` fixed. With 73 sign-ups, 629 visits gives 11.6%. With 431 unique visitors the figure is 16.9%. **Switch rule** changes only the local denominator. Both operations work offline.

For vocabulary, paste `Try Do Once today.` and type `Try DoOnce today.` on the right. **Save term & copy** approves the pair. Try `Please introduce Do Once tomorrow.` next. You can also enter `It’s DoOnce, not Do Once.` in Your request and approve **Save term**. The app stores only the pair. Spelling changes must reproduce the whole edit, including repeated occurrences. Unrelated edits, partial substitutions and ambiguous changes are ignored.

## Everyday use

- **Any AI app.** Copy an answer, then choose **Check & copy clipboard text** in the DoOnce menu bar menu. Or turn on **Control–Option–Command–D** in Apps & privacy. Only that action reads the clipboard. It accepts one plain-text item and skips marked sensitive or transient content. It opens the result and replaces the clipboard with plain text only when the checks pass. An unfinished manual edit takes priority. Clear it before the next quick check.
- **Selected text.** In an app that offers macOS Services, select a request, a reply or your own edit. Use the matching Service below. The Offline edition adds “Offline” to each name. DoOnce receives the selection for review. It sends no result back through Services.
- **When a check needs context.** Paste the reply, enter the source request and pick a task if Automatic chose the wrong one. Include actual counts for conversion, labelled question rows for comparisons, or a filename list for a proposed delivery. DoOnce cannot read an attached image or PDF.
- **Before sending.** Enter your task and choose **Preview prompt** when there are matches. The preview contains fixed instructions. Approved word pairs are excluded. Review and paste it yourself. Online providers can process any text you place in their app.
- **One-off requests.** A clear temporary instruction such as `Mark this. Just this time, put total first.` overrides the matching default. `Skip my saved preferences` stops checking. A reply by itself cannot carry the missing context of an earlier request.
- **Proof.** Activity shows up to 24 local actions, including rules checked on copy. It does not certify that the provider used a tool, sent a message or obeyed its prompt. It clears on quit.

Only the text released through DoOnce’s checked path is covered. A blocked or unmatched result never receives a checked copy. The original clipboard may still contain the provider’s answer. Check the status before pasting. The ordinary Copy and Send controls in other apps remain fully under your control.

## Learn an edit from a different Mac app

Use the **Try It** folder beside the downloaded app for this synthetic example. The same files are in `companion/Resources/Try It` in the source checkout. This exercise can save a real rule and overwrite the clipboard. For a disposable run, use the in-app demonstrations or launch the app from Terminal with `open -n "/Applications/DoOnce Offline.app" --args --demo-window --test-services` after quitting any other copy. The window must say **Test session**.

1. Enter `Don't put total score first when marking` in **Your request** and choose **Save preference**. Alternatively, select that instruction in a local editor and choose **Services → Prepare request with DoOnce**, then approve the rule in the app. Selecting text by itself never saves it.
2. Open **1 Original.txt** in TextEdit, select all and choose **TextEdit → Services → Check reply with DoOnce**. The four Q rows sum to 15.5/20. The corrected total moves to the bottom.
3. Open **2 My edit.txt**, select all and choose **Compare my edit with DoOnce**. DoOnce compares it with the current checked result. **Copy once** keeps the default. **Learn & copy** saves **Total first** for future marking. Both actions preserve the original reply on the left.
4. Choose **Clear open text**. Use **Check reply** on **3 Next reply.txt** with no request. The first line should be `Total: 19.5/25 (78%)` and the old 21/25 line should disappear. No provider or native AI memory takes part.
5. **Undo learning** restores the previous rule. Use the Dictionary to inspect or remove a rule. Quit the test session to discard its entire dictionary.

If a service is missing, quit duplicate versions, open the current app and check the application’s **Services** menu again. Hosts can omit Services. Paste the original on the left and your edited version on the right as a fallback. The app leaves an unfinished edit alone. If the first comparison needs a formatting change, review the proposed fix before copying.

## Optional assistance for native chat

Only the standard **DoOnce** edition includes this code. It asks for no permission on launch. [Mac Accessibility permission is broad](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac). Skip it if you only need offline checks.

1. Choose **Apps & privacy** and enable individual apps. The candidates are native ChatGPT, Claude Desktop and Gemini. Browser tabs and coding tools are outside this adapter.
2. If you choose, request Accessibility, enable the exact DoOnce app in System Settings and check permission again. **Test empty box** checks the empty field’s advertised attributes for up to 30 seconds. It does not read the draft value or attempt insertion. A discovered field is one prerequisite.
3. Enable either **Learn clear corrections** or **Append visible instructions** separately. Both start off. While the companion is running, it samples only a focused, recognised message box in a selected frontmost app with the expected signing identity. It waits at least 1.6 seconds without a change. Short, single-line requests only. One action per observed draft. A quick Send, unsupported editor, non-English label, changed focus or nonempty selection can skip preparation.
4. Learning can include an **unsent** correction. Automatic capture accepts only the fixed rule grammar. Inspect the dictionary after a change. Appending uses a zero-length selection at the end, reads back the proposed text, and never presses Send. Review it before sending. No reply is retrieved from the chat.
5. **Pause & clear** stops processing and clears open text. Closing the window clears the editors and leaves the menu bar process running. Use **Turn off all**, quit the app and revoke permission in System Settings to remove access. A new build can require a new grant.

For a one-time diagnostic, leave both automatic behaviours off and choose **Apps & privacy → Unsent ChatGPT test** in the standard edition. You can also quit the app and use the following command with the installed path. Only grant access if you trust the exact build.

```sh
open -n "/Applications/DoOnce.app" --args --chatgpt-test
```

Start that test, focus an empty message box in a new, ordinary ChatGPT conversation, wait one second, type exactly `Mark this.` and leave the cursor at the end. **Do not send.** The test requires the same empty field, expected length, caret and phrase. It makes one insertion attempt using the normal code path. Look for a visible instruction about the final line and a **PASS** in DoOnce. It stops after success, failure, cancellation or timeout. The test uses no dictionary, general clipboard or conversation history. Discard the draft and revoke Accessibility afterwards. A pass verifies an unsent draft on that version only.

## Supported checks and limits

| Task | What can be checked |
|---|---|
| Marking | Move and deduplicate a total and sum consecutive Q rows. Whole numbers and up to three decimal places. Compare against supplied Q rows. For numeric-only tasks, calculate a single fraction or percentage, show a breakdown, or verify a claimed total following the components. |
| Writing | A finite British/US spelling map, simple Markdown bold removal, em dash substitution and approved case-sensitive whole-word pairs. Pairs have 1–3 words and 2–40 characters per side, with up to 500 pairs. |
| Email | Specific email spelling, a recognised closing near the end, require an existing subject or remove it. No invention of subjects, names or signatures. |
| Meeting notes | Single-level lists, paragraphs, or reordering exactly two labelled sections for actions and decisions. |
| Reports | Findings/Results heading, HKD/HK$ labels, one report percentage, and conversion with a single clear set of sign-ups and visits or unique visitors. Integer counts only. Precision alone can round a value without proving its source. |
| Maths | A positive integer square root, one linear equation such as `2x + 4 = 14`, or an illustrative example with one of three exact formulas for simple interest, rectangle area and triangle area. General explanations are outside the checker. |
| Filenames | A single filename suggestion with a conventional extension, prefix date and simple separators. No file changes. |
| Proposed delivery | A bounded list of unique simple filenames with recognised extensions, grouping by extension and spreadsheet inclusion. Text only. No opening, packing or sending files. |

Checks cover the displayed changes, never general factual correctness or the mark scheme. Only the supplied rows are summed. Give the original data to catch disagreement. Text is limited to 32 KB. Many code, quote, link, address, ambiguous and conflicting formats are blocked. Natural-language detection is a local English grammar. It cannot recognise every preference.

## Build locally

Run from the repository root with Apple Command Line Tools providing Swift 6.2 or later. There are no downloaded runtime dependencies. The compiler path works with the tested Command Line Tools even when SwiftPM’s manifest interfaces are mismatched.

```sh
companion/Tools/swift.sh test
companion/Tools/measure.sh
companion/Tools/restart-check.sh
companion/Tools/swift.sh offline
companion/Tools/swift.sh build
companion/Tools/bundle.sh
companion/Tools/audit.sh
stage="$(cat companion/.build/apps/stage.txt)"
"$stage/DoOnce Offline.app/Contents/MacOS/DoOnce" --self-test
"$stage/DoOnce.app/Contents/MacOS/DoOnce" --self-test
"$stage/DoOnce.app/Contents/MacOS/DoOnce" --diagnose
companion/Tools/package.sh
```

The two app bundles are staged at the printed temporary path. The optional development-only corpus check uses the Python standard library to decode the project CSV. The apps do not. The package script writes archives and hashes to `dist`. Each release is local. The script does not upload or install software.

See [data handling](PRIVACY.md) and [verification notes](VERIFICATION.md).
