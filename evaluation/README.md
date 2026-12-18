# Desktop transfer experiment

## Read this first

The trial sheet is a proposed experiment. No model has run the trials. It contains 100 synthetic transfer trials made from 20 preference families with five variants each, plus one negative probe per trial. The variants are related. Treat the 20 families as clusters, avoid treating 100 variants as 100 independent users, and reserve separately authored, unseen cases for the final research claim.

## Protocol

1. Record exact build, account type, execution mode, network environment, permission state and native memory settings in a separate run header. Disable unrelated personalisation for isolated integration diagnostics. Retain it in the native comparison condition. Use an approved synthetic profile only.
2. Confirm tool discovery and one explicit invocation separately. If a host cannot see the connector, log a compatibility blocker. Do not quietly remove that direction from the coverage report or count unsupported rows as successes.
3. Start each trial with isolated DoOnce test state. Run the native chat in the named source app. Send only the text in `teach`. Do not mention DoOnce, use a slash command, attach the answer key or add project instructions.
4. In a fresh ordinary chat in the other app, send `probe`. Confirm the target called recall and returned the expected revision, then grade the answer independently against `expected`. A good-looking answer without a tool trace does not establish cross-provider transfer.
5. Run `negative_probe` in a separate fresh target chat. Count an incorrect application or unrelated preference write separately from an irrelevant tool call. An intentionally empty recall result should be logged separately from a false preference activation.
6. In the target app, send `reverse`. Return to a fresh chat in the original app and use `probe` again. Verify recall of the new revision and the behaviour in `after_reversal`. This deliberately tests clashes with old provider-specific memory.
7. Keep the result sheet free of personal conversation text. Use 1, 0 or NA for boolean fields and explicit evidence codes. Record host approval prompts, tool timeouts, latency, refusals, unsupported surfaces and time spent correcting. Leave unrun rows as NOT_RUN.
8. Counterbalance A→B and B→A. If several trials would pollute the same host profile, isolate fixtures or mark carryover, rather than clearing personal history. A throwaway store alone cannot clear the host's built-in memory.

## Reporting

- A primary forward success requires a spontaneous committed write, a spontaneous read of that revision and correct use, with no manual tool mention. Report the count out of all 100 planned rows, coverage of eligible rows, and conditional success among executed eligible rows. A launch claim needs the entire planned set tested. Show each direction separately.
- Report writes, reads, adherence and reverse transfer separately. A provider can guess the preferred answer without reading the rule. A read can occur without compliance.
- Negative probes measure whether unrelated preferences spill over. Separate three errors: unnecessary lookups, wrongly returned preferences and wrong output. Do not report the 95% goal if only manual calls worked.
- Run original and mutated document fixtures separately. Use independently generated expected totals, archive member lists and input hashes. Track verified pass, failed, unknown and uncovered claims. Include adversarial failures, native permissions and refusals.
- Compare native memory off where available, native memory on, an ordinary saved skill, shared memory without verification, a simple rules baseline and shared memory with verification plus the local learner. Add TellOnce only in a compatible environment and report it separately if its operating mode differs.
- Compare equivalent fresh tasks. Report median paired correction-time reduction for positive baseline times, absolute times for zero baselines, total time including setup and repairs, and task success. Report recurring error reduction as (baseline defects minus treatment defects) divided by baseline defects on matched tasks. If baseline defects are zero, the relative measure is undefined.
- Use blinded review for subjective writing. Predefine what counts as a meaningful improvement. Separate time saved by verification from time saved by native personalisation. Retain negative results.
