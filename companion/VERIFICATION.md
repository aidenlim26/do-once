# Verification record · 0.3.1

Tested on 18 December 2026 on an Apple Silicon Mac, macOS 27.0.1, Swift 6.3.3 with Apple Command Line Tools. The package targets macOS 14 and later. Other releases and Intel are unverified.

## Evidence by boundary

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

## What failed, and how it was retested

- Moving a score around a Markdown table also moved a blank separator. A full stop could hide the final supplied denominator and an invalid row could disappear from a comparison. Three new tests produced 11 failing assertions. The comparison now checks row counts independently and the edit detector preserves internal table and feedback lines. The generated suite additionally covered 120 distinct mark breakdowns, repeat checks and 120 duplicate-question variants.
- The initial copy-once interface reapplied the old default immediately, making the on-screen order disagree with the copied text. The corrected window leaves the one-off visible. Rechecked **Copy once**, **Learn & copy** and the following fresh task in both editions.
- The bundled second example included a document-ending newline. The packaged example test initially failed to offer learning. The marking import now normalises outer line breaks. The nine-process check exercises all three files.
- With more than one unzipped build, macOS kept an obsolete Offline service entry. Keeping one active Offline build and refreshing registration restored all three menu items. An early burst of synthetic sends also reported success before the receiving window showed all three inputs. The test client now keeps each named pasteboard alive for an extra second. Both final receiving windows showed the changed selection and the learned rule. Verify the result in DoOnce. A dispatch return alone is insufficient evidence.
- The interactive conversion demo kept 16.9% on the left and changed the right side from 11.6% to 16.9% when switching denominator. Both real dictionaries showed zero entries after testing. Automatic controls and the shortcut stayed off in the regular profile.

## Handoff replay

`companion/Tools/measure.sh` compiles an independent development runner against the tested Swift library. It uses the 100 original rows in `evaluation/desktop-trials.csv`. These are **20 base families with five phrasings each**, reused during development. The inputs and expected answer pairs are visible in `Tools/Measure.swift`. A passing row requires both parsed corrections, the right scoped rule, an exact expected result, repeat verification and no match for an unrelated request in either direction. The runner feeds synthetic plain-text answers, not a model.

| Iteration | Passing rows | Checked outputs | Observation |
|---|---:|---:|---|
| Initial coverage | 65/100 | 130 | Thirteen families implemented. Seven outside the evaluator. |
| Added source-bound forms | 95/100 | 195 | The parser split “check it and show the addition”. |
| Parsed single directives before splitting | 100/100 | 200 | No incorrect matches on the 200 unrelated prompts in this replay. |

The score is a regression check on familiar, deliberately structured examples. It is not an independent accuracy estimate, real activation rate, time saving estimate, or evidence of automatic use in ordinary chat. The original desktop trial results sheet remains untouched. Unsupported formats and negative cases are exercised separately.

The conversion demonstration reuses the counts and identical 16.9% replies recorded in `evaluation/web-control.json`. The local definition changes the checked copy to 11.6% for visits or accepts 16.9% for unique visitors. That is evidence of the local transformation. It says nothing about the original model’s memory settings.

## Native provider readiness

- ChatGPT 26.1215.22330 was installed and running. The signed companion verified the running process identity. The owner enabled Accessibility for 0.3.0. Its diagnostic confirmed the grant. The computer-control tool separately disallowed interaction with the ChatGPT app, so a blank draft could not be supplied. The test remained unarmed. The updated 0.3.1 signed build reported Accessibility off. Its in-app test correctly kept Start disabled. No grant was changed by the test runner.
- Gemini 1.147.5.1526 was installed. Computer control was unavailable for the Gemini app. Its editor was untested.
- Claude Desktop was absent. Its compatibility remains untested.
- No submitted question, returned native response, provider-side compliance or live transfer between AI providers has been verified for this build.

## Reproduce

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
