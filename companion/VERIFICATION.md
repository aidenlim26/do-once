# Automatic activation · Verification for 0.5.0

Tested on 19 December 2026 on Apple Silicon, macOS 27.0.1, Swift 6.3.3. The most important outstanding measurement is the fraction of eligible conversations that activate end to end in real, signed-in installations. **There is no measured live success rate yet.**

The Chrome test revealed a follow-up editor called “Work with ChatGPT”, a “Latest response” navigation heading, a suggested answer in an empty editor and a singular “Mark” column. The patched adapter handles these in isolated browser tests. These changes address the conversation layout after sending. The missed insertion on the welcome page remains unexplained.

## What we observed in providers

| Surface | Observed | Still unverified |
|---|---|---|
| ChatGPT web | A signed-in Chrome test used identical fictional marks with no local rule, total last and total first. Neither configured draft gained an instruction. One send produced 15.5/20 twice and no receipt. Calling the installed helper separately produced both instructions and both corrected versions. The profile's extension loading and foreground state could not be confirmed. | Live insertion, confirmation, learning, transfer and verification after the compatibility changes. |
| Gemini web | A blank chat exposed the Gemini rich editor and Send message control. A fictional draft was cleared unsent. The temporary chat toggle changed while the URL stayed the same. | Sent-message and completion controls, end-to-end extension use and cross-provider transfer. |
| Claude web | The browser offered sign-in. No credentials were entered. | The live editor, replies and extension. |
| ChatGPT for Mac | Installed and a running signed application identity matched. Computer control did not allow the native chat test. | The actual composer, transcript, insertion and reply path. |
| Gemini for Mac | Installed. Computer control was unavailable for this native client. | The same native steps and running identity. |
| Claude for Mac | The supported desktop client was absent. | All live steps. |

The in-app browser had no DoOnce extension. The ChatGPT temporary conversation tested only the interface. DoOnce excludes known temporary modes. No extension was loaded into the user's Chrome profile. No permission or login item was changed. A terminal permission result describes the test runner and does not demonstrate consent for the downloaded GUI app.

The ChatGPT page lacked the older message-role and article markers. It exposed **You said** and **ChatGPT said** screen-reader headings, a table spacer and a Copy control after the response. Reproducing these features in an isolated page broke the initial adapter. The revised adapter checks short, structurally identified headings, the associated user text, the corresponding copy toolbar and the stable body. A new-chat page may remount before receiving its address. The adapter waits for that identity before accepting a replacement. The Gemini finding added a private-mode gate based on the visible control.

## Test results on controlled data

### Recognition and matching

The replay in `Tools/Measure.swift` uses 100 existing CSV rows. They cover 20 preference families with five introductions each. Each row has a teaching and a reversal condition. The starting point was commit `3b232b1`. Both runs used the same original teaching text, requests and canned outputs. The former direct checker passed 200/200, even when activation failed.

| Automatic step in a staged turn | 0.4.0 baseline | 0.5.0 |
|---|---:|---:|
| Confirm a sent correction | 200/200 | 200/200 |
| Match next request, insert and check after a pause | 26/200 | 200/200 |
| Check after a sampled request clears at 50 ms | 26/200 | 200/200 |
| Insert during the 50 ms case | 0 | 0 |
| Exact instructions on an additional eight-rule profile | 33/57 | 57/57 |
| Unwanted activations in that profile | 19/95 | 0/95 |

The 0.5.0 replay also recorded zero activations on the 200 repeated unrelated controls. A second set of 30 requests retrieved all 30 expected saved defaults with zero triggers on 33 unrelated phrases. Explicit current precision was assessed separately. The phrasing sets in `Tools/ActivationCases.swift` are authored regression cases. Additional conversational examples uncovered 23 initial issues, including polite questions with a clear recurring scope, ordinary school requests and non-academic meanings of “score”. They now pass in the Swift suite.

These examples were visible during tuning. Repetitions, short supported requests and scripted replies make percentages unsuitable as estimates for unseen conversations. The 50 ms test guarantees a sample before the clear. A real native app may never expose that sample.

### Native controls

- **91 Swift tests** passed. The two release executables also passed 79 internal checks each. Only the standard menu bar app is in the automatic download. The legacy sandboxed editor is built from source for regression coverage.
- The owned-process test starts its own AppKit chat window. Its test-only identity gate permits just that live child. The release checks signed provider identities instead. The monitor confirmed teaching, appended the right instruction without an explicit field-change notification, verified a result and checked a 70 ms rapid send without an insertion. It ignored an unrelated request.
- On one final timing run, the edit-to-instruction times were 533 ms, 541 ms and 546 ms on controls labelled ChatGPT, Claude and Gemini. They include a deliberate 400 ms pause and scheduling. These timings come from the same test application using three layouts.
- The panel tests exercised a missing-row block, one unsent follow-up, a checked second response, confirmed reversal and simulated screen sleep. During development a foreground change interrupted tests. The check stopped. The final two consecutive runs retained the same foreground editor while showing the correction. The helper never posts a synthetic Send.
- The restart test used nine separate processes, followed by all nine browser/desktop combinations sharing a temporary file. It checked the empty state, teaching, reuse in the other adapter, reversal, stale checks, stale Undo, pause and removal. It did not connect a real browser tab to a live native client.

### Browser controls

- Six Node groups exercised the framed Swift helper, sender and origin limits, ordinary routes, malformed input, stale revisions, unauthorised operations, teaching and all nine provider pairs. Temporary profiles held fixed rules only.
- A nonpersistent WebKit fixture exercised the page adapter and controller against three synthetic sites and all nine ordered provider pairs, each after a pause and an immediate send. It also tested reversal, both kinds of Undo, tables, first-chat remounts, 12 interruptions and exclusions per site, the alternate ChatGPT headings and private-mode indicators.
- Chrome for Testing 161.0.8219.4 loaded the extension installed by the actual installer into a disposable profile. A separately compiled test host used the same Swift code with storage forced to a temporary directory. Browser navigation was fulfilled by local documents. External host resolution was disabled. No provider account, API or live endpoint was involved.
- **All six send cases passed** across the three simulated layouts. The click path included a visible instruction after a pause. The immediate Enter path checked the reply without one. In one run the extension displayed the suffix after 502 ms on Claude, 504 ms on Gemini and 501 ms on ChatGPT. Timing depends on the machine, application and test sampling. The 12 local documents also covered reversal, real editor Undo, login-field cancellation, temporary mode, delayed chat identity and a table with separate total.
- The empty-dictionary control left the fictional wrong answer untouched and displayed no DoOnce result. With the same prompt and reply, a saved preference produced a local 15.5/20 from 4 + 2.5 + 6 + 3. The provider page still displayed 17.5/20. Reversing the choice moved the corrected total. The included recording shows these two placements with both activation paths. The provider layout is simulated and the model output is fixed.

### Packaging and regressions

The build checks the signed payloads and direct imports. It refuses a test host, an unexpected extension origin or extra capabilities. The installer checks used an isolated home directory for a fresh install, upgrade, conflicting registration, linked destination and scoped removal. The separate Python project passed 225 tests and its lint and formatting checks. The [build guide](README.md#build-locally) contains reproducible commands. An audit does not prove that every OS service is offline.

## How to assess a live rollout

Use only fictional data in ordinary chats where you have opted in. Keep the app and version fixed within a run. Start with an empty test dictionary if possible. Avoid changing personal rules just to collect data. A new project, special tool invocation, private chat, manually pasted instruction or hand-edited assistant answer is not a natural activation.

1. Record a no-rule control. Send a clear preference, then count whether a new local save appeared. An assistant saying “Got it” alone counts as no evidence.
2. In another fresh chat, use the same short task without the preference. Test both normal pauses and immediate sends. Repeat across all ordered provider pairs and include unrelated prompts and one-off exceptions.
3. Count visible draft changes separately from sent instruction matches. Count answer checks, valid repairs and incorrect interventions separately. Missing receipts and inaccessible layouts belong in the denominator. Never turn a plausible answer into a pass without evidence.
4. Reverse the preference and repeat with the same marks. Record only synthetic trial ID, provider, version, timing, send method and outcome. Keep message contents and personal accounts out of logs.
5. Pause or disable the relevant integration. Repeat the task. A matching model answer can persist because the provider has its own context. There should be no new DoOnce instruction or check.

No adapter can force a third-party model to obey, identify every composer, independently validate an image or guarantee factual accuracy. These tests distinguish local behaviour from those open questions.
