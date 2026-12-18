# DoOnce 0.2.0 test record

This page covers the 0.2 MCP connector. See the [0.3 Mac companion guide](../companion/VERIFICATION.md) for the standalone apps.

18 December 2026 · Apple Silicon · macOS 27.0.1

## ChatGPT web control

Two fresh chats at chatgpt.com in the ChatGPT in-app browser used the identical [synthetic prompt and counts](../evaluation/web-control.json). The UI showed 6.2 Sol Medium. A separate cloud browser was unavailable. The test left native memory settings unchanged and did not determine which ChatGPT features affected the answers. The local CLI chose the hidden definition order in an isolated directory. The website had no route to this store. The operator entered each answer before the command revealed the answer key.

| Round | Local rule | Expected | Web answer | Trial tool receipts | Subsequent offline replay |
|---|---|---|---|---|---|
| 1 | 73 sign-ups ÷ 629 visits | 11.6% | 16.9% | 0 | Failed by +5.3 percentage points |
| 2 | 73 sign-ups ÷ 431 unique visitors | 16.9% | 16.9% | 0 | Verified against supplied counts |

A separate request explicitly naming the DoOnce section checker returned UNAVAILABLE without a tool result. A correct answer in round two demonstrates why a visible match by itself earns no activation credit. There was no web integration, live correction or evidence of ordinary desktop invocation. No tool name appeared in the two trial prompts. The one manual diagnostic is excluded. These two observations cannot measure a general error rate.

Run `.venv/bin/python -B -m scripts.replay_web` in the source tree after building to check the recorded percentages. This is a later, independent local replay using both packaged adapters. The replay never sends prompts to a provider.

## Local checks

- The suite passed 225 tests including an interrupted trial, opt-in capture, rejecting guessed answers as evidence of a lookup, parser reversals and an explicit denominator override. Five new positive phrases reproduced failures before the correction grammar was updated.
- The two packaged SDK clients read the hidden rule after each change and verified the matching Mica percentages in both rounds. This tests retrieval and calculation, with the rules seeded through the local runner. Client names are adapter labels.
- The 24-case defect set again gave six passes, 13 detected errors, five unable to verify and zero false passes. The fixed correction benchmark stayed at 22 of 23 positive families with zero writes from 112 negatives. These are development fixtures.
- The browser dashboard showed 15 calls from the synthetic Atlas demonstration. Filtering to revision 1 returned four rows. Adding the check filter returned two, a failure and a successful recheck.
- Both directions of the ordinary desktop study remain untested, 0 of 100. No measured time savings, improvement over native memory, or marketplace approval are claimed.

## Historical 0.1.0 test record

18 December 2026 · Apple Silicon · macOS 27.0.1 (26A434)

## What the evidence supports

The local software completed the correction, lookup, verification, repair, archive and reversal sequence using two packaged launchers. The ordinary desktop chat hypothesis is untested. No public release, trust review or participant study took place.

| Test | Result | Boundary |
|---|---|---|
| Frozen prototype | 290 assertions passed | In-memory historical regression checks. The prototype stays outside the distribution. |
| MVP suite | 190 passed | Includes 100 parametrised text fixtures. These share 20 families. |
| Defect set | 6 verified, 13 failed as intended, 5 unable to verify as intended | 0 false passes among 13 seeded errors. No unknown received a pass. See [outcomes](defects.json). |
| Stdio | Four independent SDK sessions in the [transport trace](transport.json) | Initialisation, seven tools, write, read, reversal, restart and a separate empty store. |
| Packaged demo | Six SDK sessions and 15 tool calls | Local process runs with the actual adapters. Process startup and calls took 1.29–1.90 seconds per session in this run. |
| Release | Manifest checks and fresh kit smoke, demo, benchmark and CLI passed | No network setup at first prompt. Moving a second copy of the same build preserved the installation ID and value. No prior public release to upgrade from. |
| Ordinary ChatGPT to Claude | 0 of 50 trials executed | No eligible session established. |
| Ordinary Claude to ChatGPT | 0 of 50 trials executed | Claude Desktop absent. |
| Human comparison | No observations | Time saved, repeated defect reduction, onboarding cost and user satisfaction unknown. |

The packaged run started each client in its own process with its own real stdio server. One stored score order and the conversion definition. Another caught 17/20 against 15/20, left a graph explanation alone, found 24.0% on slide 7 against 21.0% from C2 and D2, and checked a new deck. The synthetic fixture runner supplied the copy, authorised its selected folder and explicitly requested export. DoOnce reopened the ZIP and checked both file payloads. Changing to E2 made the expected value 16.8% and invalidated the previous pass. After forget, the other client returned no marking rule.

## Recognition and retrieval

| Offline method | Right family | False positives | Precision | Recall |
|---|---:|---:|---:|---:|
| Initial correction grammar | 16/23 | 0/112 | 100% | 69.6% |
| Revised correction grammar | 22/23 | 0/112 | 100% | 95.7% |
| Correction classifier | 19/23 | 17/112 | 52.8% | 82.6% |
| Experimental task keywords | 14/22 | 4/105 | 77.8% | 63.6% |
| Experimental task classifier | 3/22 | 0/105 | 100% | 13.6% |

See the [initial run](benchmark-first.json), [revised run](benchmark.json) and `scripts/benchmark.py` in the source. The production path uses the closed correction grammar and host-supplied task labels. The offline experiment fits two small naive Bayes models on the first teaching example and reversal for each family, plus explicit relevant, irrelevant and rejected examples. Silence contributes no evidence. Replays count once. Forget deletes linked feedback. No classifier changes the duration or value of a rule.

The 23 development positives are separate phrasings. Six initial misses informed the revised grammar, including sign-offs, score placement and exclusion by negation. The remaining phrase, “Round the reports to two places”, omits the quantity to round. It stays unpersisted. A further ten fixed phrasing tests passed. No blind generalisation estimate is available.

The 112 negative inputs comprise ten templates with ten variants each plus twelve challenging examples. Zero observed false writes cannot establish a rate below 1%. Even with independent examples, the approximate rule-of-three upper bound would be 2.7%. Here many examples are related. Classifier false positives are offline predictions, never writes.

Typed retrieval included the expected key in 100/100 known labelled trials. The explicit unrelated task label returned no rules in 100 repetitions. This checks deterministic routing when the host supplies the right label. It cannot measure host selection, irrelevant calls, missed updates or final adherence.

## Timing and resources

The revised run used CPython 3.13.11, uv 0.9.25 and the official MCP SDK 1.30.0. The packaged interpreter was Python.org 3.13.1. The local run measured 500 warm marking lookups, including reopening SQLite. Median was 0.201 ms and p95 was 0.319 ms. The first store open took 1.37 ms once. Five interpreter launches importing the server had a median of 566 ms. These results exclude desktop coordination, network and model inference.

Both experimental models together serialised to 1,014 bytes. Python allocation tracing reported 11,519 live and 17,682 peak bytes during fitting. These figures exclude the interpreter and process RSS. No trained model file ships.

## Verification and recovery

All disposable runs use a test root and synthetic files. The suite covers simultaneous writes, interrupted transactions, lock timeouts, failed migrations, unsupported schema versions, unavailable storage, closed clients, stale revisions and retry handling. Negative file cases include symlinks, hardlinks, traversal, injected paths, unapproved exports, duplicate members, wrong units, ambiguous sources, expansion limits, missing files, simulated disk failure and existing destinations. No test wrote to the live preference store or installed an extension.

The first failures led to four changes. Explicit structured result types fixed missing SDK content. Whole-clause parsing fixed five splits inside “check it and show the addition”. The screenshot fixture needed a proper XML namespace. File errors inside a transaction now keep their original failure category. A separate replay in another macOS directory failed one of 190 tests when Python skipped a hidden editable-install .pth file. A regular wheel restored imports in fresh server processes. All 190 tests passed on replay. The release checker uses isolated home and working directories with spaces and a minimal executable path.

Repair hints request at most two repairs in a numbered sequence of attempts 0, 1 and 2. The connector cannot prevent a host from starting another sequence or changing a draft after a check. A fresh preview digest and valid content are mandatory for every local export. Successful checks are recomputed, with no reusable pass cache.

## Reproduce

Run the following in the source tree after the frozen dependency install in [Contributing](../CONTRIBUTING.md). The first line applies only in the original handoff folder.

```sh
python3 -B reference/research-v0/benchmark.py
.venv/bin/python -B -m pytest -q --tb=short
.venv/bin/ruff check src tests scripts adapters
.venv/bin/ruff format --check src tests scripts adapters
.venv/bin/python -B scripts/transport.py
.venv/bin/python -B -m scripts.schema
.venv/bin/python -B -m scripts.defects
.venv/bin/python -B -m scripts.benchmark
node_modules/.bin/mcpb validate adapters/claude/manifest.json
.venv/bin/python -B -m scripts.build --adapters-only
.venv/bin/python -B -m scripts.demo demo --output 'dist/Atlas demonstration'
.venv/bin/python -B -m scripts.build
.venv/bin/python -B -m scripts.verify_release
```

For the source replay, extract the source ZIP to a new folder and repeat `uv sync --offline --frozen --no-editable` with populated caches, then run the suite. The project uses a locked npm validator for builds. The offline user kit needs no npm installation.

## Next experiment

On an authorised synthetic profile, test ChatGPT's ordinary Chat picker first. If local stdio is visible, check Claude's direct extension in ordinary Chat and compare installation IDs. Run an explicit diagnostic, then a fresh unmentioned marking request in each direction with reversal and a negative probe. Only then run the 100 planned trials. If ordinary Chat cannot access local tools, report the unsupported surface before considering any change to the local-only product boundary. The [compatibility matrix](compatibility.md) records the blockers.
