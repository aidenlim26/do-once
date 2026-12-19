# DoOnce for Mac · 0.4.0

DoOnce keeps a small dictionary of corrections on one Mac. It applies them to the next relevant plain-text reply, recalculates supported figures, and checks the result again before offering a checked copy. The same dictionary serves replies from different AI apps in that edition.

**Choose DoOnce Offline for maximum isolation.** It runs in [Apple’s App Sandbox](https://developer.apple.com/documentation/xcode/configuring-the-macos-app-sandbox) with neither network entitlement. Choose **DoOnce** for optional native chat assistance. It can learn confirmed corrections, prepare drafts, match completed answers and offer a checked copy or one unsent follow-up. Compatibility with the three provider apps is experimental. Both have a menu bar icon and a side-by-side editor.

## Choose one download

| | DoOnce Offline | DoOnce |
|---|---|---|
| Local dictionary, edit learning and checked copy | Yes | Yes |
| Input from any provider | Paste, selected-text service or explicit clipboard action | Same |
| Background clipboard or keyboard monitoring | None | None |
| Automatic draft preparation and reply checks | Excluded at compile time | Optional, off by default |
| macOS network restrictions | App Sandbox, no network client or server | Outside App Sandbox. No networking code in this build |
| Accounts, server, cloud storage, telemetry, remote model, Python or MCP required | None | None |

The editions use different stores. Installing both does not synchronize their preferences. The 0.2 MCP connector has its own data and installation. The companion does not connect to it.

## Install

1. On an Apple Silicon Mac with macOS 14 or later, unzip one download, move the app into Applications and open it. Quit any earlier copy of that edition before upgrading. Keep only one unzipped version of each edition so macOS can find its Services. The development build was tested on macOS 27.0.1. Earlier systems are deployment targets and remain untested.
2. Choose **Overview → Try a sample chat**. Switch the total between last and first. **Quick send** skips insertion. **Missing row** demonstrates a blocked copy and a single follow-up. These simulated turns use the real local checking logic. The sample never reaches an AI app. **Done** discards the temporary dictionary. Explicit Copy actions still use your local clipboard.
3. To keep your own rule, save it on Overview or choose **Check a reply** and enter `Put the total last when marking.` in **Your request**. Choose **Save preference**. You can also select exact rules in **Dictionary**.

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

Only **DoOnce** includes the cross-app reader. It starts off for a new profile. It targets ordinary, foreground ChatGPT, Claude Desktop and Gemini on this Mac. It does not attach to browser tabs or use an MCP, a coding mode or an AI account. Layout support is **experimental for every listed provider**. The [verification record](VERIFICATION.md) separates real Mac tests from synthetic data and untested providers.

1. In **Overview**, choose **Save preference** for the marking example or add a rule in **Dictionary**. For a first run without saving, try the sample chat instead.
2. Choose **Apps & privacy**. Select **Allow drafts** beside the apps you use. Choose **Enable learning & instructions** or select the two behaviours individually. The feature settings apply to all the draft apps you choose. Enable **Check replies** separately for each app where you want it.
3. Choose **Request Accessibility** if you trust this build. macOS requires your approval for the exact application in System Settings → Privacy & Security → Accessibility. A previous build’s grant may be unavailable. Return to DoOnce and choose **Check permission**. [Apple explains the scope of this permission](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac).
4. If you want DoOnce to start each time you sign in, enable **Open DoOnce at login**. This also selects quiet startup. You can change it independently. If prompted, approve the login item in System Settings. Keep one current copy in Applications. These controls use [Apple’s login-item service](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp).
5. Close the window. Use your normal AI app. You never have to mention DoOnce. Choose **Overview** from the menu bar to reopen the window. **Pause & clear** stops checks and erases open text. **Turn off all** removes DoOnce’s app selections. Quit to stop the process.

### What happens during a conversation

- **Learn.** Type a clear instruction such as `Don't put total score first when marking`. After you send it, the companion looks for a new user message that matches the observed draft. It saves a recognised choice in the local dictionary. The next confirmed instruction for that topic replaces the old one. Assistant replies cannot teach rules. Vocabulary changes need your approval.
- **Prepare.** Focus the empty message box, type `Mark this.` and pause. DoOnce leaves an existing draft alone until you edit it. A short, complete request can trigger after 0.4 seconds. Other eligible requests wait at least 1.6 seconds. A visible instruction can appear below your request. DoOnce uses the insertion point at the end and reads back the draft. It never presses Send. Inspect the draft before sending. Removing the instruction suppresses another automatic append in that draft.
- **Check.** With reply checking enabled, DoOnce looks for the same message list and a fresh matching user turn. It needs one answer with a completion control, no observed streaming state and stable text for at least 1.2 seconds. If it saw your request before a quick Send, it can still check the answer without an insertion. It can miss a send that happens between observations.
- **Use.** An answer that passes needs no interruption. A problem can produce a small card for 12 seconds. **Preview** shows the corrected text on the card for up to 30 seconds. Automatic previews require an additional opt-in and can expose text on a shared screen. **Copy checked** copies the local correction. **Review** brings the original and result into the editor. The menu bar offers the latest result for up to two minutes. Display sleep, system sleep or switching Mac users clears it sooner. Your AI app’s own Copy still returns its original text. An existing edit in DoOnce is protected.
- **Recover.** When a supported marking, email, meeting or report check fails, **Draft one follow-up** can add fixed plain-text instructions to the same empty message box. You can also opt in to preparing that unsent draft automatically. DoOnce rechecks the original turn, requires the box to be focused and empty and makes at most one attempt. You decide whether to send. If you do, the next matching answer is checked against the original task. No second retry. Incomplete evidence means no checked copy.

You can use **Services → Compare my edit with DoOnce** on an edited version of a recent checked answer without re-importing it if the DoOnce editor is empty. Approval is still required. There is no general monitoring of other documents.

### Prove what happened

Open **Activity**. The per-app indicators report what has happened at least once since the last clear or launch. **Box found** is recognition of the composer. **Inserted** means a visible instruction was read back. **Matched** means a newly observed user message matched the draft. **Received** requires an identified completed answer. **Checked** means a local result passed the matched checks, possibly after repair. The event list distinguishes a prepared request from a check after sending. A dash is missing evidence. These observations cannot identify why the provider chose a particular answer.

For an isolated unsent test, choose **Apps & privacy → Compatibility tests & unsent learning → Test an unsent draft**. Select the app, start the test, open a new blank chat and focus the empty message box for a second. Type exactly `Mark this.`, leave the cursor at the end and **do not send**. A pass requires a visible final-line instruction and exact read-back. Discard the draft. The test suspends regular assistance while it is open and uses a disposable rule. The standalone command `open -n "/Applications/DoOnce.app" --args --chatgpt-test` opens the same diagnostic with ChatGPT selected.

**Test empty box** only checks advertised attributes in an empty field. The separate unsent learning option can save a recognised draft after 1.6 seconds even if you never send it. It replaces confirmed-message learning. Use it only if that behaviour suits you.

### If nothing happens

Check that a rule is enabled, the correct app is selected and the menu bar shows access. Keep the same foreground window through completion. Automatic preparation supports short single-line English requests up to 600 UTF-8 bytes. A selected range, unfinished text, rich attachment, unsupported label, changed field, unfamiliar message structure, tool output or missing completion control can stop the workflow. The companion does not download attachments, take pictures of your screen or fill in missing data. Use **Services**, **Check a reply** or the clipboard shortcut whenever a layout is unavailable.

## Supported checks and limits

| Task | What can be checked |
|---|---|
| Marking | Move and deduplicate a total, sum consecutive Q rows and recalculate adjacent question percentages with up to two decimal places. The automatic reader can accept simple accessible Question/Marks tables with an optional Percentage column. Whole numbers and up to three decimal places. Compare against supplied Q rows. For numeric-only tasks, calculate a single fraction or percentage, show a breakdown, or verify a claimed total following the components. |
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
companion/Tools/view-check.sh
companion/Tools/view-check.sh --native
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
