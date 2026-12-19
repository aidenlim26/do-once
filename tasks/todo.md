# DoOnce | First implementation pass

All boxes refer to the new MVP. The earlier research prototype is frozen evidence. Start at T01. Record the actual test command, outcome, date and unresolved issue with each completed task. A host limitation should block only the affected evidence. Continue all independent engineering and fixes. Estimates indicate the relative size of a focused change, with S for one or two main files and M for three to five.

## 0 · Start with the riskiest assumption

- [x] **T01 · Identify host capabilities** — S · Starts here · `docs/compatibility.md`
  - Record macOS and app versions, normal chat versus agent mode, available installation routes and permission needs. Revisit official pages in the source map. Do not look inside unrelated conversations.
  - Verify the matrix includes separate entries for installed, discoverable, explicitly callable, automatically invoked, blocked and untested. Mark missing clients accurately.
- [x] **T02 · Establish the build and baseline** — S · After T01 inventory · `pyproject.toml`, lockfile
  - Choose a pinned official MCP SDK and supported interpreter. Preserve the prototype. Set up isolated data and temporary test directories.
  - Verify a clean environment runs `python3 -B reference/research-v0/benchmark.py` with 290 historical checks. Record any variance. Confirm no writes to the real preference database.
- [x] **T03 · Persist one preference across processes** — M · T02 · `store.py`, migration, storage tests
  - Save a score-order rule to a new per-user SQLite store. Read it from a separate process and resolve the current revision after a restart.
  - Verify a test directory containing spaces works. Two simultaneous writes must not leave inconsistent current rows.
- [x] **T04 · Exercise MCP end to end** — M · T03 · `server.py`, transport tests, demo runner
  - Implement initialisation, tool listing, update and recall through stdio. Use two real client processes with distinct labels and the same isolated data directory.
  - Verify A writes, B reads, B reverses, A reads the replacement. A second test store sees nothing. Confirm stdout contains only protocol traffic.

**Checkpoint 1.** Save a small reproducible transport trace. Start testing minimal host manifests as early as possible. T15 and T16 can proceed from T04 while the rest is developed. Establish whether a normal chat can see the tool before polishing it.

## 1 · Make corrections useful

- [x] **T05 · Resolve natural corrections** — M · T04 · `preferences.py`, tool schemas, parser tests
  - Map direct corrections and paraphrases to supported keys. Split compound preferences. Reject quoted instructions, hostile document text and ordinary facts. A recognised update takes immediate effect for future relevant tasks.
  - Verify a direct correction, a synonym, an explicit one-off, a quote, a negation and a contradictory update. No additional scope questions.
- [x] **T06 · Retrieve only what matters** — M · T05 · `preferences.py`, recall tool, relevance tests
  - Use task type, output format and topic, across enabled apps without a project allowlist. Return short matching records only.
  - Verify marking triggers the score rule, a graph explanation does not, and the stored rule survives time, a directory change and another host.
- [x] **T07 · Provide user control** — M · T06 · `store.py`, `cli.py`, management tools, revision tests
  - Add list, explain, pause, undo, forget and export. Check expected revisions. Keep destructive controls separate from reads.
  - Verify retries are idempotent, stale writes are rejected, pause prevents use, undo restores a prior value and forgetting clears derived state across both clients.

**Checkpoint 2.** Run all prior tests. Review sample outputs for accidental data retention, permission changes and recurrences of the old time-based defaults.

## 2 · Verify the result

- [x] **T08 · Standardise evidence** — S · T04 · `checks/result.py`, result tests
  - Define verified, failed and unable-to-verify outcomes, including input basis, issue code, source location, expected, actual, coverage and repair hint.
  - Verify that missing evidence and partial coverage never produce a blanket pass. Distinguish a supplied value from an inspected source file.
- [x] **T09 · Mark totals and required sections** — M · T08 · arithmetic and heading checkers, unit tests
  - Recompute scores and inspect text headings. Reject duplicate IDs, missing denominators, impossible scores and headings inside code fences.
  - Verify all examples in `examples/expected.md`, including a wrong total, missing component and correct result.
- [x] **T10 · Identify a source metric** — M · T08 · CSV reader, formula registry, binding tests
  - Bind client, month, numerator, denominator, scale and rounding to one source row. Keep computations in a fixed, typed registry.
  - Verify 21.0% and 16.8% from the same row, plus other clients and months. Duplicate rows, unsupported units and zero denominators must never be guessed.
- [x] **T11 · Check an actual presentation** — M · T10 · PPTX reader, fixture builder, slide tests
  - Generate a genuine minimal deck from the supplied slide specification. Read labelled text in the saved PPTX. Return the exact mismatch and source coordinates.
  - Verify stale, corrected, reordered, duplicated-label and image-only decks. Inspect output bytes independently. A text-only fixture cannot pass this task.

**Checkpoint 3.** Have two local client processes recover a preference, run an independent check, receive a failure, correct a fixture and pass the recheck. Replacing the source or changing the rule must invalidate the previous result.

## 3 · Prepare the delivery

- [x] **T12 · Preview safe filenames** — S · T06 · `checks/names.py`, name tests
  - Apply an approved name convention to selected names. Preserve extensions and detect conflicts before creating anything.
  - Verify impossible dates, case collisions, duplicate normalised names and traversal are refused. Originals stay untouched.
- [x] **T13 · Preview and create a clean package** — M · T11 and T12 · `pack.py`, archive checker, packaging tests
  - Resolve a user-authorised input selection. Validate the delivery manifest. Create a fresh ZIP on explicit export intent only. Re-open and inspect its entries.
  - Verify missing appendix, raw spreadsheet, malicious path, symlink, duplicate filename, oversize and existing destination cases. A successful ZIP contains exactly the approved files. No external delivery.

## 4 · Integrate and iterate

- [x] **T14 · Evaluate local learning** — M · T07 · `learning.py`, offline comparison, learner tests
  - Compare a simple rules baseline with a small classifier using explicit feedback and unseen phrasing. Target correction recognition and relevance. No persistence prediction.
  - Verify repeated retries count once, a reversed preference is active immediately, and forgetting prevents recreation from cached feedback. Report model size and timing. Use the simpler route if it wins.
- [x] **T15 · Build the ChatGPT adapter** — M · T04, refresh after T13 · `adapters/chatgpt/`, packaging check
  - Verify current root manifest and stdio MCP schema. Bundle a discoverable skill and server dependencies. Confirm paths work from an extracted package.
  - Validate the package, then check ordinary Chat in an authorised test environment. Record local versus cloud thread limitations. A test in Work or Codex is a separate observation.
- [x] **T16 · Build the Claude adapter** — M · T04, refresh after T13 · `adapters/claude/`, bundle test
  - Build a standalone .mcpb for Claude Desktop and validate its manifest. Point its launch command to the same memory service or shared per-user database.
  - Verify discovery in Claude's ordinary Chat tab if available. Report any trust, binary, account or permission issue. Never substitute Cowork or Code.
- [ ] **T17 · Measure host selection and bounded retries** — M · T07 and T13–T16 · adapter descriptions, evaluation log
  - Test explicit calls separately from natural unmentioned queries. Use the trial protocol on authorised synthetic accounts. One failed direction is not a full pass.
  - Verify no more than two repair requests, no silent failure, no instructions in user projects, and clean failure when an app cannot supply a file. If no live client is available, deliver the untouched trial log and mark live testing pending.

**Checkpoint 4.** Keep a client-by-client record of install, explicit access, natural activation, cross-provider transfer, source access and successful recheck. Investigate and fix any failed layer that can be addressed in the workspace.

## 5 · Deliver a reproducible release candidate

- [x] **T18 · Test safety and failure recovery** — M · T13–T17 · resilience tests, test runner
  - Exercise parser limits, poisoned input, stale writes, duplicate calls, migration failure, missing files, a locked database, disconnected clients and partial writes.
  - Run the full suite from a disposable clean copy. Show that neither an untrusted document nor a preference grants permission or alters any real user data.
- [x] **T19 · Prepare installable packages and documentation** — M · T18 · build scripts, README, privacy and uninstall docs
  - Produce versioned artefacts for each supported host. Include exact commands for install, smoke test, demo, benchmark and removal. Keep release archives free of personal data, development caches and internal instructions.
  - Verify a user can unpack and exercise the local demo without hidden environment state. Confirm upgrade preserves preferences and uninstall offers explicit separate data removal.
- [x] **T20 · Report the outcome and choose iteration two** — S · T19 · `docs/results.md`, `docs/compatibility.md`
  - Record every actual test command, result, unsupported case, host version, benchmark denominator and failure mechanism. Separate synthetic, live client and human-study evidence.
  - Fix the highest-impact reproducible failure, run the affected and full tests again, and identify the next experiment. Return artefact locations and outstanding decisions. Do not publish or claim unmeasured success.

**2026-12-18 · T01, T02** `sw_vers`, `uname -sm`, `find /Applications ~/Applications` (app names), `PlistBuddy` (Info.plist) and official pages in docs/compatibility.md. ChatGPT present, ordinary local thread untested. Claude Desktop missing. `python3 -B reference/research-v0/benchmark.py` passed 290/290 in memory. `uv lock --offline && uv sync --offline --frozen` passed after initial dependency download. CPython 3.13.11 and mcp 1.30.0 pinned to the tested minor and SDK. No live store used.

**2026-12-18 · T03, T04** `.venv/bin/python -B -m pytest -q` passed 2 store tests including concurrent writes. `.venv/bin/python -B scripts/transport.py > docs/transport.json` passed 4 separate SDK sessions including reversed state and isolated control. Fixed missing structuredContent by typing the result mapping. Early adapter checks passed with jsonschema against Agent Plugins 1.0.0 and `node_modules/.bin/mcpb validate adapters/claude/manifest.json`. Host checks remain separate.

**2026-12-18 · T05, T06, T07** `.venv/bin/python -B -m pytest -q` 126 passed after fixing five compound-clause failures. `.venv/bin/python -B scripts/transport.py > docs/transport.json` passed again. Includes 100 known trial text pairs offline, relevance, one-off and malicious input rejection, revisions, pause, inspection, local export, undo and deletion. No real trial scores. Finite English grammar and fixed style vocabulary only.

**2026-12-18 · T08, T09, T10, T11, T12** `.venv/bin/python -B -m pytest -q --tb=short` passed 134 tests after repairing the screenshot fixture's missing DrawingML namespace. `node seed.mjs` with the local authoring runtime and `.venv/bin/python -B scripts/appendix.py` generated the saved samples. Inspected all seven rendered pages and the PDF. Independent lxml and pypdf checks passed. Seeded slide 7 shows 24.0%, expected 21.0%, then 16.8% under visits. Names preview tested. No OCR, chart or full-document claim.

**2026-12-18 · T13** `.venv/bin/python -B -m pytest -q --tb=short` passed 169 tests. Fixed five file errors incorrectly reported as database errors. Audited ZIP paths and exact payloads, no overwrite, stale preview and manifest rejection, read-only selections and partial-write cleanup. Local folder selection is explicit. Host permissions remain unmodified.

**2026-12-18 · T14** `.venv/bin/python -B -m pytest -q tests/test_learning.py` passed. `.venv/bin/python -B -m scripts.benchmark` recorded an initial 16/23 and a tuned 22/23 correct families at 0/112 negative writes vs model 19/23 at 17/112. This is development data. The learner stays offline. See docs/benchmark-first.json and docs/benchmark.json for model size, traced allocation and timing.

**2026-12-18 · T15, T16** `.venv/bin/python -B -m scripts.build --adapters-only`, `.venv/bin/python -B -m scripts.demo demo --output 'build/demo first'` and `.venv/bin/python -B -m scripts.schema` passed. Bundled dependencies, both manifest launches with a minimal PATH, structured receipts, local cross-process rule transfer, reversal, failure, repair, audit and forget passed. Both packages are unsigned. No desktop installation or real Chat activation established. T17 stays open.

**2026-12-18 · T18** `uv sync --offline --frozen` and `.venv/bin/python -B -m pytest -q --tb=short` from unpacked source under `build/clean alpha/` passed 184 tests. `.venv/bin/ruff check src tests scripts adapters` passed. `.venv/bin/python -B -m scripts.defects` returned 6 verified, 13 failed, 5 unable out of 24 with zero false passes. Local repair bounds and trial log isolation verified. T17 blocked for both live directions, 0/100 run.

**2026-12-18 · T19, T20** `.venv/bin/python -B -m scripts.build` and `.venv/bin/python -B -m scripts.verify_release` passed on final kit. `shasum -a 256 -c SHA256SUMS` passed for all four files. Final source copied to the Git workspace. One initial transport failure there traced to macOS hidden .pth handling. `uv sync --offline --frozen --no-editable` fixed it. `.venv/bin/python -B -m pytest -q --tb=short` passed 190/190 and both Ruff checks passed. `npm ci --offline --ignore-scripts --no-audit --no-fund` and a second build produced identical hashes. `.venv/bin/python -B -m scripts.demo demo --output 'dist/Atlas demonstration'` generated the local report and evidence. Checked the report at 375 px and 1120 px, all seven links and receipt expansion. See docs/results.md and docs/compatibility.md. Both host packages are unsigned. No live installation, publication or personal data use.

**2026-12-18 · T17 partial** Local retry and permission tests passed. All 100 rows remain NOT_RUN, 50 per direction. No authorised synthetic profile and no Claude Desktop installation were available. Test ordinary ChatGPT Chat discovery first, then Claude Chat, shared installation ID and a bidirectional correction with no tool mention. Explicit calls and local clients earn no automatic-activation credit. No measured time saving or live success rate yet. The owner retains the licence and release decisions.

## 6 · Attribution and independent checks · 0.2.0

- [x] **T21** Replay natural marking reversals including the observed prefix and typo. Retain rejection of quoted, temporary and contradictory requests.
- [x] **T22** Add a supplied-count conversion check and a local activity view that separates writes, lookups, checks and missing evidence.
- [x] **T23** Build a reversible blind test with isolated preferences, matched prompts, independent scoring and a disconnected control. Rebuild and test both adapters.
- [x] **T24** Test the web surface separately, record limitations, verify the distributed kit and push to main as requested. Web control calls do not count towards T17.

Initial finding · The 0.1.0 parser rejected the prefixed change. An installed plugin and plausible score placement do not establish any tool use. OpenAI documents desktop-only stdio as unavailable on ChatGPT web.

**T21** · 2026-12-18 · `PYTHONPATH=src .venv/bin/python -B -m pytest tests/test_preferences.py -q` reproduced 5 misses. After targeted normalisation all 137 passed. No broad fuzzy matching or new authority.

**T22** · 2026-12-18 · Regenerated tools via `.venv/bin/python -B -m scripts.schema`. First full suite passed 217. The snapshot, trace and trial tests then passed 8/8 (`pytest -q tests/test_probe.py tests/test_diagnostics.py`), including interrupted sessions, a correct guess without receipts and private file modes. Local tracing remains opt-in.

**T23** · 2026-12-18 · `.venv/bin/python -B -m pytest -q --tb=short` passed 225. `scripts.defects` recorded 6 verified, 13 detected errors and 5 unable, with zero false passes. `scripts.benchmark` repeated 22/23 and 0/112. The isolated demo passed both randomized rounds. Dashboard filters narrowed 15 events to 4 on r1 and 2 checks. Added guided launchers and removed overridden definitions from reported file-check revisions.

**T24 web** · 2026-12-18 · Two new chatgpt.com conversations in the in-app browser gave 16.9% twice. A separate explicit diagnostic returned UNAVAILABLE. No cloud browser endpoint was accessible. The CLI control ran in a disconnected store. `.venv/bin/python -B -m scripts.replay_web` caught the first result by +5.3 pp and verified the second offline. See evaluation/web-control.json. No T17 rows changed.

**T24 distribution** · 2026-12-18 · `.venv/bin/python -B -m scripts.build`, `.venv/bin/python -B -m scripts.verify_release` and all four SHA-256 checks passed. Both Ruff checks passed. The extracted source passed 225 tests after a fresh `uv sync --offline --frozen --no-editable`. Tested both packaged entry points with the original marking reversal, including the typo. Revision 1 returned last and revision 2 returned first. The unpacked Mac kit generated Report.html, Activity.html, Blind.html and a local catalog. Normal data directory remains absent. Commit target is origin/main. The kit is unsigned and the installed client configuration is unchanged.

## 7 · Local macOS companion · 0.3.0

The owner approved a native companion with local-only learning and durable correction of supported outputs. Keep the ordinary chat goal. No hosted service, credentials, background transcript collection, system-wide typing capture or automatic submission. Test each phase on synthetic inputs in a disposable home.

- [x] **T25 · Probe** Build a small Swift app. Check native accessibility, editable text, changes, explicit submission, response visibility, denial and provider availability before integrating.
- [x] **T26 · Local learning** Recognise direct corrections, infer rules from before/after edits, keep a reviewable dictionary and discard raw samples. Exercise reversal, pause, deletion, relaunch and isolation.
- [x] **T27 · Enforce** Bind rules to relevant tasks, repair supported replies locally, independently recheck, block ambiguous checked output, cover overrides and conflicts. Keep raw provider output and checked results distinct.
- [x] **T28 · Integrate** Deliver a Mac menu bar app with setup, opt-in provider adapters, activity, editable results, pause and permission-free paths. Test synthetic workflows and failure modes.
- [x] **T29 · Distribute** Build, verify and exercise the download, audit the data boundary, run both test suites, document limitations and demonstrate. Keep support evidence separate by provider.

**T25 · 2026-12-18** Compiled companion/Tools/FieldProbe.swift with Swift 6.3.3. Own AppKit window passed read, edit, 2 change events, explicit fixture submit and reply. AXIsProcessTrusted returned false for the probe. No external text read. ChatGPT 26.1215.22330 and Gemini 1.147.5.1526 bundles present. Claude Desktop absent. Cross-app evidence remains separate. Build permission-free local editing first.

**T26 · 2026-12-18** `companion/Tools/swift.sh test` passed 10 Swift Testing functions, including 19 correction, 17 rejection, 10 edit and 7 negative edit cases. Verified private file mode, stale write rejection, link refusal, relaunch, isolated profiles and omission of surrounding text. The installed Command Line Tools have mismatched PackageDescription interfaces. Used swiftc directly with Apple’s Swift Testing runtime and explicit test library path. No system changes or dependency downloads.

**T27 · 2026-12-18** `companion/Tools/swift.sh test` passed 27 functions after simplifying a Swift expression the compiler timed out on. Both supplied mark formats, recomputed totals, a duplicate total, the same 16.9% under two definitions, task-specific vs general rules, dictionary edits, restarts and stale transfers covered. The local engine checks its edited output per rule before handoff. Unsupported formats with active rules cannot be copied as checked. Provider rendering and arbitrary factual accuracy remain outside that check.

**T28 · first window** · 2026-12-18 · 30 Swift tests passed. Built both editions with `companion/Tools/swift.sh build`, `companion/Tools/swift.sh offline` and `companion/Tools/bundle.sh`. The icon compiler required access to macOS services. Staged bundles outside the Desktop file provider to avoid Finder metadata invalidating the ad-hoc signatures. Both passed 18 temporary-profile checks with `--self-test`. In an isolated Offline window, saving the original “Don’t put total score first when marking” correction changed 17.5/20 to 15.5/20 at the bottom, moving the line triggered “Total first”, and Pause cleared the text. No external AI permission requested. Next, reduce repeated handoff friction and stress-test the privacy boundary.

**T28 · 2026-12-18** · Implemented menu bar, dictionary, direct edit detection, one-off overrides, explicit clipboard command, optional shortcut, selected-text service, Activity, pause, demo and opt-in draft monitor. A Swift 6.3.3 optimisation crash on a bound setter was resolved with an explicit closure. The shortcut registration succeeded. A tool-directed key did not prove system-wide dispatch. A private named pasteboard and two throwaway stores passed 25 checks per signed edition. Added a consent-gated ChatGPT test for the same approved empty field and exact synthetic phrase with at most one append attempt. No settings changed automatically. Initial diagnostic saw the signed running ChatGPT identity and no Accessibility grant. Gemini was installed but not running, Claude Desktop absent. Provider-level activation remains separate.

**T29 · in progress** · Fresh archive checks passed on macOS 27.0.1 arm64. Both app payloads passed `codesign --verify --strict` and `companion/Tools/audit.sh`. The compiler excludes the Accessibility adapter from Offline, which declares App Sandbox alone. No direct network imports detected. Extracted source rebuilt both apps without dependency downloads. `companion/Tools/swift.sh test` passed 47 functions. `companion/Tools/measure.sh` progressed from 65/100 to 95/100 to 100/100 on the known, scripted handoff inputs after fixing compound correction parsing. 200 expected outputs and 200 unrelated task checks. These are development fixtures, not 100 real desktop conversations. The 0.2 release rebuilt under a temporary output directory and passed `scripts.verify_release` with all four checksums. The original trial sheet is unchanged.

**T29 · live Mac checks · 2026-12-18** · After the owner enabled Accessibility, the signed companion confirmed permission. Computer control blocked the native ChatGPT app and was unavailable for Gemini. The unsent ChatGPT test stayed unarmed. No message was sent. Tested both installed editions using a separate AppKit client and `NSPerformService` with a fixed synthetic reply on a private named pasteboard. The real windows showed 17.5/20 corrected to 15.5/20 (77.5%). Switching the temporary preference in Offline moved the result from last to first with identical input. The standard edition also showed the expected first-line prompt preview. Cleared the temporary text, confirmed both dictionaries remained empty and quit both apps. The shortcut worked with the Offline test window active. System-wide delivery remains unverified.

## 8 · Field-test fixes · 0.3.1

- [x] **T30 · Marking round trips** Reproduce and fix lost score edits around Markdown tables, terminal punctuation and partial source rows. `companion/Tools/swift.sh test` reproduced 11 failed assertions in 3 functions. All 51 passed after the fix. Tested both directions through an isolated on-disk dictionary and a fresh reload.
- [x] **T31 · Learn from outside edits** Add consent-based input for a selected request and a selected edited version. Verify the complete exchange in both signed apps. Never return dictionary data to the calling process or save a selection by itself.
- [x] **T32 · Final handoff** Keep the original authorised bundle separate, exercise the corrected build, rerun regression and privacy checks and deliver local archives with instructions.

**T31 · 2026-12-18** · Both 0.3.1 editions registered three one-way Services. The test client in `companion/Tools/ServiceProbe.swift` supplied only fixed synthetic selections to each disposable test window. An earlier Offline build shadowed two Services. Verified the duplicate against its ZIP, retired the duplicate Offline app, refreshed registration and confirmed the current paths for all six menu entries. A rapid dispatch could return success before the recipient recorded a selection. Kept the named board alive longer and checked actual UI receipts. Fixed a one-off preview that reverted after copying and an import that missed an edit with a trailing newline. Repeated the edits and next-task checks in both windows. The earlier 0.3.0 standard app stayed intact. Its grant did not transfer to 0.3.1. The new in-app ChatGPT diagnostic correctly kept Start disabled without access. No system permissions were changed by the runner.

**T32 · test results** · `companion/Tools/swift.sh test` passed 53 functions including 120 generated score breakdowns, 120 damaged variants and both natural instructions from the marking example. `companion/Tools/restart-check.sh` passed nine fresh processes including the three packaged samples, edit persistence, a private term and forgetting. The first run exposed the sample's final newline and passed after the import fix. The development replay passed 100/100. Both final signed apps passed 43 self-checks each and the binary audit. The second example moved the total. The fresh third reply changed 21/25 to 19.5/25 (78%) without repeating any instruction. Verified the Offline shortcut inside the test window and both conversion demo definitions. Both regular dictionaries were empty after the tests. No native AI message sent. No claim of automatic activation in an external provider.

**T29, T32 · final distribution · 2026-12-18** · `companion/Tools/package.sh` produced two Apple Silicon app archives, a source archive and a SHA-256 manifest in the local 0.3.1 kit. All three passed decompression and hash checks. Extracted bundles, samples and documentation matched the delivered copies. Rebuilt and signed both applications from the extracted source in a path with spaces. Repeated the Swift tests, restart check, replay and binary audit there. Direct launches of the extracted apps in the temporary folder logged a macOS sandbox-extension warning. Both returned success with 43 checks. The identical Downloads executables ran those checks without that warning and their windows worked. Confirmed all six service entries resolve to 0.3.1. `.venv/bin/python -B -m pytest -q` passed 225. Both Ruff checks passed across 46 files. Rebuilt the earlier connector in a temporary output folder and passed `scripts.verify_release`, all four hashes and companion example link checks. The source kit includes the synthetic trial definitions and numeric web control. No private transcripts or user dictionary files were shipped. The preview is ad-hoc signed and lacks Apple notarisation. Live native provider activation remains unverified.

## 9 · Everyday Mac companion · 0.4.0

- [x] **T33 · Activation.** Detect eligible requests and corrections without a wake phrase. Protect typing, overrides, selections and private terms. Keep a quick send eligible for checking even when preparation was missed.
- [x] **T34 · Response detection.** Gate each provider and reply access explicitly. Require a fresh matching user turn, an unambiguous assistant answer, completion controls and stability. Check failure paths with synthetic data.
- [x] **T35 · Verification and recovery.** Recheck a separate local copy. Offer an explicit checked handoff or a single, constrained follow-up for supported failures. Never submit a message, reuse stale results or learn from an AI response.
- [x] **T36 · Everyday use.** Make setup, menu status, review, edit learning, optional login launch, pause and erasure clear. Demonstrate a complete simulated conversation without permissions or outside accounts.
- [x] **T37 · Release evidence.** Verify both packaged editions, isolation, privacy, realistic timing, negative cases, regression and documentation. Distinguish live provider evidence from test fixtures.

**T33 · 2026-12-19** · Reviewed 0.3.1 and the handoff. Existing support ends at a paused draft or an explicit selection. Earlier app permission and provider access do not carry over as verification of this build. Keep 0.3.1 intact and use disposable data throughout.

**T33 · first checks** · `companion/Tools/swift.sh test` passed 53 baseline functions and then 57 with the new activation policy. Added a 400 ms threshold for a finished short request, a 1.6 s deliberate pause otherwise, strict opt-ins for confirmed corrections and reply checks, and context for quick sends. Selections, active edits, field identity and verified read-back still need the provider adapter.

**T34 · pairing checks** · `companion/Tools/swift.sh test` passed 62 and then 65 functions. A new user message must match the observed draft in the same list. Older messages are structural references only. Tests reject changed identities, switched containers, wrong echoes, missing anchors, large answers, code, unrecognised structures, stale revisions and pauses during streaming. Three different synthetic accessibility layouts exercise the reader. No desktop provider compatibility inferred.

**T35 · 2026-12-19** · `companion/Tools/swift.sh test` passed 70 functions, including 18 combinations of simulated teaching and checking across three layouts, with both quick and prepared sends. The same controller handles the app and the test conversations. Verified correction-only access, interrupted streams, no repeated insertion, expiration, changed output, refusal of side-effecting tasks, no private text in retry guidance and one retry maximum. User submission remains separate.

**T36 · first integration** · Both the native reader and the new SwiftUI views type-checked. Added an Overview, permission-free guided chat, optional status card and menu actions, opt-in learning from confirmed messages, per-provider reply access, optional visible follow-up preparation, login controls and quiet launch. The initial isolated preview launched and its 43 existing self-checks passed. The desktop tester returned cgWindowNotFound for that preview. Building app-owned render probes as a second line of evidence. Swift crashed generating a bound setter in the login control, the same toolchain issue encountered in 0.3.0.

**T33, T34, T36 · native evidence · 2026-12-19** · The initial test session exposed only the application handle as its window. We kept identity checks in place. After the desktop exposed its controls, three runs of the two-process AppKit fixture passed. The fixture sends fixed numeric steps through a private pipe. Only the freshly launched test child is eligible. It exercised actual AX focus, selected text insertion and read-back, new user echo, a partial answer without a completion control, completion and a separate corrected result. The UI test also opened the isolated Mac window, reversed the sample preference, verified quick-send recovery, blocked a missing row, prepared and submitted one synthetic follow-up inside the demo, verified a private copy and saw zero dictionary entries on exit. Simulated consent switches remained independent. No external AI app was used. Six minimum-size view snapshots exposed a transparent sample background. Changed the sheet background and checked the new rendering. Swift compiled the login control using an explicit setter closure.

**T34–T36 · additional checks** · Added a strict Question/Marks table path with a third Percentage column when present. It waits for the scoped completion signal before reading cells and refuses missing or complex cells. Improved per-question percentage correction without modifying feedback. `companion/Tools/swift.sh test` passed 72 functions. Added separate per-app evidence for a recognised box, insertion read-back, matched message, completed answer and successful local copy check. This lets the user distinguish a provider’s own formatting from observed DoOnce work.

**T36, T37 · app tests** · First debug preview passed 78 checks, including confirmed learning, omission of private text from receipts, changed or expired cards, one unsent follow-up, blocked copying, recovery from edited selections and pause. The first optimised builds caught a Swift concurrency diagnostic in a test helper. Kept the helper on the main actor and removed the reference from a short-circuit closure. Expanded the unsent test to all three candidate apps and made it suspend normal monitoring temporarily.

**T33, T34 · scope and streaming regression** · An adversarial set found 37 failed assertions in two functions. The background matcher confused grading with email flags, calendars, music, road grading and similar noun overlaps. It could also act on a definition request or unit conversion. Tightened automatic eligibility while retaining manual suggestions. A progress indicator at list level now withholds completion even with a Copy button. All 75 functions passed on the next run. The additional visible preview is opt-in, with an explicit Preview button when hidden.

**T33–T36 · 2026-12-19** · `companion/Tools/swift.sh test` progressed to 77 then 79 functions. A thumbnail in a user echo contributes no text. Unchanged inherited drafts never trigger writing or unsent learning, although a confirmed send can be checked. A new sample must still have the same conversation after the final read. The automatic adapter checks for multiple selections, reads button labels lazily, cancels on app changes and clears temporary results on display sleep, system sleep or session changes. `companion/Tools/view-check.sh --native` exercised native focus before typing, a field append and read-back, streaming and completion, the collapsed and expanded repair panel with the same foreground editor, a quick send, blocked copy, one unsent follow-up, verified second answer and user reversal with contradictory AI text. A simulated display sleep removed the recent result. Test dialogs, login-item registration and provider sessions remain separate from local evidence.

**T37 · 2026-12-19** · The first zip extraction passed integrity, file comparison, signature and both 78-check self-tests. Rebuilt both editions from its source zip in an empty path with spaces. Repeated the 79 Swift functions, 100-row replay and nine process steps, audited and tested the rebuild. The bundle script now resolves the physical staging path, removing a launch warning on temporary paths. The isolated Offline GUI reversed the preference, passed private copy, blocked a missing Q3, prepared one unsent draft, rechecked the second sample and left zero entries. The generic missing-row explanation was unclear. Added specific messages for gaps, repeats, impossible marks, missing, extra and mismatched source rows. All 80 Swift tests passed. Rebuilding the kits with this fix.

**T36–T37 · focus regression · 2026-12-19** · An overlapping diagnostics run displaced the native fixture during the preview check. Five independent panel runs passed. Narrower assertions then isolated the foreground change during the expanded panel by starting both self-tests and the diagnostic when the first panel appeared. Command-line launches now use the prohibited activation policy. Quiet app launches start as menu bar apps. Three combined reruns with 79 self-checks per app, diagnostic and the two-process native test all passed, including focus retention for both panel sizes.

**T37 · final · 2026-12-19** · `companion/Tools/package.sh` created two signed Apple Silicon application archives, a source kit and checksums. Verified checksums, unpacked both, compared files with the staged builds, checked signatures, payloads, entitlements and imports using `companion/Tools/audit.sh`, then ran 79 checks in each copy in Downloads and each extracted copy. Rebuilt both from the delivered source zip in a separate directory. Both rebuilt applications passed their 79 checks. The clean source passed all 80 Swift tests, nine separate process steps, 100 replay rows across 20 families with 200 checked outputs, the two-process Mac test and nine view renders. The final two Swift style warnings were cleared by naming the closure arguments, with byte-identical app bundles after rebuilding. `swift-format lint --strict` passed for changed Swift files. The older implementation passed 225 tests, Ruff lint and formatting, plus a separate temporary build and release verification with two client launchers. No provider invocation is inferred from those results.

**Final window and live limits · 2026-12-19** · In the downloaded Offline app’s isolated session the missing-row sample named Q3, save and undo restored zero entries, and pause and resume worked. The previous companion’s editor was empty. Quit that instance, left its files intact and opened the regular 0.4.0 build. The regular window displayed the original 17.5/20 and corrected 15.5/20 in both the prepared and quick-send demonstrations. After closing the sample it showed zero saved entries, no automatic access, no login item and zero provider events. Its own refreshed permission control offered Request Accessibility despite a positive terminal diagnostic. No system permissions or login items were changed. Computer control disallowed ChatGPT and was unavailable for Gemini. Claude Desktop was absent. No external messages were sent. Live drafts, received answers and successful transfer between the actual providers remain unverified.
