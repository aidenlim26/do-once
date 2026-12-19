# Verification record · 0.4.0

19 December 2026 · Apple Silicon · macOS 27.0.1 · Swift 6.3.3 · Apple Command Line Tools. The apps target macOS 14 or later. Earlier systems and Intel remain untested.

**Verified on this Mac** — a separate local app received a visible instruction, produced a synthetic answer and kept focus while DoOnce displayed the corrected version. DoOnce also blocked an incomplete answer and prepared a single unsent follow-up. These tests used a temporary dictionary and fictional data.

**Still experimental** — automatic access in native ChatGPT, Claude Desktop and Gemini. No conversation in any of these apps has established automatic activation, answer recognition, end-to-end correction or a live transfer between providers. Pasting text, the explicit clipboard check and Services are independent of the automatic reader.

## Evidence for this release

| Test | Result | Boundary |
|---|---|---|
| `Tools/swift.sh test` | 80 test functions passed, including parameterized tests. | Includes three synthetic accessibility layouts, 18 teaching and checking combinations across those layouts, 120 generated mark breakdowns and 120 duplicate-question variants. These are local fixtures. |
| `Tools/view-check.sh --native` | Passed with two Mac processes. An empty text area gained the request, accepted the suffix and exposed the exact combined value. The new matching user turn led to streaming, a completion control and a separate checked result. Both sizes of the correction card preserved the foreground editor. | Only the newly launched test application is eligible. It supplies synthetic data using fixed numbered steps. The standard app’s signature allowlist stays unchanged. Sample timestamps advance under test control. |
| Native recovery | A quick send had no insertion. A missing Q2 blocked copying. One follow-up appeared in the empty text area and remained there until the next synthetic user step. Its answer passed. A later confirmed instruction changed the order despite conflicting assistant text. A simulated display-sleep notification discarded the latest answer. | The test has no connection or send control. It does not grant permissions, switch accounts or put the real display to sleep. |
| Interactive Mac window | In a disposable session the sample chat changed total placement, repaired 17.5/20 to 15.5/20, exercised quick send, blocked a missing row, drafted a follow-up, checked the second sample and copied to a private pasteboard. The real dictionary was untouched. Simulated draft and reply permissions were separate. | The final Offline window was also tested using the downloaded bundle’s disposable profile. The guided sample runs locally. No login registration, live account, real provider access or system permission was changed. |
| `Tools/view-check.sh` | Nine local views rendered, including light and dark layouts, the minimum-size window, paused state, correction card and expanded preview. | Views used synthetic data. No other app was captured. |
| `--self-test` | 79 checks passed in each signed app. Included persistence, settings, isolated clipboard operations, edit learning, undo, failed checks, changed or expired results, one follow-up and pause. | The development signatures are ad hoc. These checks do not establish notarization or delivery of a system shortcut from another app. |
| `Tools/restart-check.sh` | Nine independent processes taught, reapplied, reversed and removed preferences and a spelling pair. The saved profile excluded sample text. | A temporary profile was used. |
| `Tools/measure.sh` | All 100 rows passed with 200 checked outputs and no incorrect matches on the unrelated prompts in the replay. | The same 20 familiar families are reused with five phrasings each. This cannot estimate general accuracy or a real chat activation rate. |
| `Tools/audit.sh` | Both signatures and payloads passed. Neither build had direct network imports. Offline had only the App Sandbox entitlement and no cross-app Accessibility imports. | The standard edition runs outside the sandbox. A static audit cannot guarantee how other apps, operating system services or future builds behave. |
| Earlier connector | 225 Python tests passed. Lint and formatting checks passed. | The older MCP product has a separate store. Its results do not measure native chat compatibility. |

## Provider readiness

- **ChatGPT** was installed and a running process matched its signing identity. The computer-control tool disallowed interaction with this app. The draft test did not run in ChatGPT.
- **Gemini** was installed. Computer control was unavailable. Its message box and replies remain untested.
- **Claude Desktop** was absent. Its message box and replies remain untested.

A read-only terminal diagnostic reported Accessibility available in its own execution context. This cannot establish permission for an app launched from Finder. In the current build use **Apps & privacy → Check permission**. Use **Test an unsent draft** for a single insertion test. The **Activity** indicators describe events since launch or the last clear. A match or insertion in isolation does not establish a verified answer. The provider may also use its own memory.

## Failures and fixes

- Background matching initially treated unrelated tasks such as marking an email as read or scoring music as grading. Two test functions reported 37 failed assertions. Restricting automatic actions to task-specific language retained the intended marking prompts. The regression tests now pass.
- A list-level loading indicator could be missed while a Copy button was present. The reader now waits. It also requires a fresh matching message, stable answer text and the same conversation at the final read. An image thumbnail may sit beside the user echo. It never supplies source marks. The table checker uses text rows only. A gap, duplicate, invalid score or disagreement with supplied rows now identifies the question to review in the editor, without copying the scores into Activity.
- Returning to a prefilled message box could have triggered a new insertion or unsent learning. A stable existing value is now left alone until edited. A confirmed send can still be checked. A removed suffix does not get appended again in the same observed draft.
- The first window-server attempt exposed no distinct window. The test skipped cross-process access until the real Mac test window was available. Repeated runs then passed without weakening identity checks. A transparent sample sheet and compiler issues in the login and test helpers were corrected and retested.
- Launching both bundles using an aliased temporary path with duplicate slashes produced a system file-extension warning. The bundle tool now returns a canonical physical path. Both self-tests and the read-only diagnostic ran cleanly from that path.
- A concurrent launch test interrupted the foreground editor while the diagnostics were running. Five standalone card checks passed. Running both app self-tests and the diagnostic during a new card reproduced the foreground change. Command-line checks now use a nonactivating launch policy. Three consecutive combined trials passed with the same editor still focused.

## Reproduce the 0.4.0 tests

Use the build commands in [the guide](README.md) from the source root. `Tools/view-check.sh --native` creates only a transient developer test window. A line starting with `UNAVAILABLE` means the relevant part did not run. A logged-in graphical session and permission for the test process may be necessary. Never grant access solely to run the rest of the tests. The per-app guide also explains how to separate an observed local change from a provider’s own behaviour.

## Earlier evidence · 0.3.1

The following results were recorded on 18 December 2026. They cover the earlier version, including operating-system delivery of Services in both editions. Those delivery tests used only one unzipped version of each app at a time.

### Earlier checks

| Boundary | Evidence | What it does not establish |
|---|---|---|
| Small Swift field probe | The app read and changed an editable synthetic field, observed two change events, submitted only to its own test handler and read the synthetic result. The initial permission check returned false. | Access to another application |
| Swift rules engine | 53 Swift Testing functions including parameterized cases. Tested direct statements, one-off overrides, scoped rules, edit learning, unsafe data, term conflicts, repeated edits, reversals, arithmetic, menus’ underlying action logic, stale previews and private storage up to 500 word pairs. | Open-ended language understanding |
| Native Mac window | In an isolated session the original negative score instruction saved **Total last**. Pasting 17.5/20 with four rows gave 15.5/20 at the bottom. Moving the corrected total triggered **Total first**. Pause cleared the editors. | Reading a real AI provider’s output |
| App self-tests | Both signed editions passed 43 checks each using a disposable directory and a named test pasteboard. The tests cover two definitions, word learning, persistence, reversal, undo, pause, Services inputs, clearing and blocking unsafe transfers. | OS delivery of a global key press, ordinary app clipboard permissions or menu registration in every host |
| macOS Services | In both editions a separate AppKit client supplied a request, reply and changed Markdown selection. Verified receipt in the windows. **Copy once** preserved the old rule. **Learn & copy** learned **Total first** and left the incorrect original on the left. With the request cleared, the next 21/25 answer became 19.5/25 (78%) on the first line. | Invocation or selection support inside any particular provider |
| Restarts | Nine independent processes used a disposable dictionary. A stable synthetic directive taught score last. The next process used it. A reviewed edit reversed it. Fresh processes reused the new order and an approved spelling pair. Clearing returned to the blank control. The persisted record omitted the sample text. | The process test supplies its own drafts and elapsed times. No provider interaction occurs. |
| Offline audit | The build’s only entitlement was App Sandbox. No direct network or cross-app Accessibility consumer imports were present. The optional edition contained the expected Accessibility APIs and no direct network imports. | No assurance about other applications, backups, future builds or software running with equal privileges |
| Earlier MCP implementation | 225 Python regression tests passed. | Automatic native chat invocation |

Control–Option–Command–D registered and checked the synthetic clipboard in the active Offline test window. Global delivery from another host remains unverified. The permission-free menu action and paste workflow remain available.

### What failed in 0.3.1 and how it was retested

- Moving a score around a Markdown table also moved a blank separator. A full stop could hide the final supplied denominator and an invalid row could disappear from a comparison. Three new tests produced 11 failing assertions. The comparison now checks row counts independently and the edit detector preserves internal table and feedback lines. The generated suite additionally covered 120 distinct mark breakdowns, repeat checks and 120 duplicate-question variants.
- The initial copy-once interface reapplied the old default immediately, making the on-screen order disagree with the copied text. The corrected window leaves the one-off visible. Rechecked **Copy once**, **Learn & copy** and the following fresh task in both editions.
- The bundled second example included a document-ending newline. The packaged example test initially failed to offer learning. The marking import now normalises outer line breaks. The nine-process check exercises all three files.
- With more than one unzipped build, macOS kept an obsolete Offline service entry. Keeping one active Offline build and refreshing registration restored all three menu items. An early burst of synthetic sends also reported success before the receiving window showed all three inputs. The test client now keeps each named pasteboard alive for an extra second. Both final receiving windows showed the changed selection and the learned rule. Verify the result in DoOnce. A dispatch return alone is insufficient evidence.
- The interactive conversion demo kept 16.9% on the left and changed the right side from 11.6% to 16.9% when switching denominator. Both real dictionaries showed zero entries after testing. Automatic controls and the shortcut stayed off in the regular profile.

### Handoff replay history

`companion/Tools/measure.sh` compiles an independent development runner against the tested Swift library. It uses the 100 original rows in `evaluation/desktop-trials.csv`. These are **20 base families with five phrasings each**, reused during development. The inputs and expected answer pairs are visible in `Tools/Measure.swift`. A passing row requires both parsed corrections, the right scoped rule, an exact expected result, repeat verification and no match for an unrelated request in either direction. The runner feeds synthetic plain-text answers, not a model.

| Iteration | Passing rows | Checked outputs | Observation |
|---|---:|---:|---|
| Initial coverage | 65/100 | 130 | Thirteen families implemented. Seven outside the evaluator. |
| Added source-bound forms | 95/100 | 195 | The parser split “check it and show the addition”. |
| Parsed single directives before splitting | 100/100 | 200 | No incorrect matches on the 200 unrelated prompts in this replay. |

The score is a regression check on familiar, deliberately structured examples. It is not an independent accuracy estimate, real activation rate, time saving estimate, or evidence of automatic use in ordinary chat. The original desktop trial results sheet remains untouched. Unsupported formats and negative cases are exercised separately.

The conversion demonstration reuses the counts and identical 16.9% replies recorded in `evaluation/web-control.json`. The local definition changes the checked copy to 11.6% for visits or accepts 16.9% for unique visitors. That is evidence of the local transformation. It says nothing about the original model’s memory settings.

### Native provider readiness in 0.3.1

- ChatGPT 26.1215.22330 was installed and running. The signed companion verified the running process identity. The owner enabled Accessibility for 0.3.0. Its diagnostic confirmed the grant. The computer-control tool separately disallowed interaction with the ChatGPT app, so a blank draft could not be supplied. The test remained unarmed. The updated 0.3.1 signed build reported Accessibility off. Its in-app test correctly kept Start disabled. No grant was changed by the test runner.
- Gemini 1.147.5.1526 was installed. Computer control was unavailable for the Gemini app. Its editor was untested.
- Claude Desktop was absent. Its compatibility remains untested.
- No submitted question, returned native response, provider-side compliance or live transfer between AI providers has been verified for this build.

### Reproduce the earlier checks

Use the commands in [the guide](README.md). The underlying tests and demonstrations use synthetic data. `--demo-window` runs with a separate in-memory dictionary, an isolated synthetic shortcut clipboard and no draft monitor. `--diagnose` in the optional edition only reports permission state, installation, running state and signing identity. `--chatgpt-test` has a separate, deliberate consent step. Do not grant permissions just to run the automated tests.

### Test the real macOS Services handoff

Use a local build. Quit other copies and use only synthetic data. Run the following from the repository root. Check the window title says **Test session** before continuing.

```sh
stage="$(cat companion/.build/apps/stage.txt)"
open -n "$stage/DoOnce Offline.app" --args --demo-window --test-services
xcrun swiftc -swift-version 6 -parse-as-library -module-cache-path companion/.build/modules \
  companion/Tools/ServiceProbe.swift -o companion/.build/ServiceProbe
companion/.build/ServiceProbe offline teach
```

Confirm **Total last**, then click **Save preference**. Run `companion/.build/ServiceProbe offline sequence`. Check for **Detected edit · Total first**. If needed, run `request`, `reply` and `edit` individually, verifying each step before advancing. Click **Copy once**, then **Learn & copy**, clear open text and run `companion/.build/ServiceProbe offline next`. Expect **19.5/25 (78%)** first. To repeat with the optional edition, use `DoOnce.app` and substitute `companion` for `offline`. Quit the temporary sessions afterwards. The development client calls [AppKit’s NSPerformService](https://developer.apple.com/documentation/appkit/nsperformservice(_:_:)) on named synthetic pasteboards. Only the receiving app’s state establishes receipt.
