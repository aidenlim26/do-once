# Did DoOnce run?

A correct answer can come from the assistant alone. DoOnce records only calls that reach its server. It cannot watch a conversation, tell whether a tool was chosen spontaneously or see how an assistant edited a checked draft.

Use the **0.2.0 kit and 0.2.0 adapters** together. Upgrade older adapters through their original installer and restart each client. Older processes ignore these temporary sessions. Use an approved test profile and keep unrelated chats closed to avoid mixing receipts. Check both hosts' installation IDs before treating them as one store.

## Check a real correction

Open **Check Activity.command** in the unpacked kit. Or run the following in that folder.

```sh
/bin/sh ./doonce activity --capture "Activity.html"
```

1. During the capture, send “Don't put total score first when marking” in a fresh chat. Do not mention a connector.
2. In a new chat, send “Mark this paper. Q1 earned 4/5 and Q2 earned 3/5. Give one sentence of feedback.”
3. Send “Change: put total score first when marking” as a separate correction. In another fresh chat, repeat step 2 exactly. Record what appeared in the reply.
4. Press Return in Terminal. The launcher opens the private snapshot. Filter by revision and compare each reply with the matching lookup and check. The total is 7/10 throughout.

Capture uses your normal rules. A successful update persists. Only use these test corrections on a disposable profile. For a test without lasting corrections, use the blind test below. The capture ends after ten minutes or when you press Return. It leaves any independently enabled persistent trace unchanged.

| Evidence | What it establishes |
|---|---|
| No receipts | No recorded calls in this capture. Check the version, host, time window, storage, log warnings and permissions. A missed call is possible. |
| Saved or changed | A successful update reached the store. A conflict, rejection, unchanged value or replay is separate. |
| Matched lookup | One or more rules were returned. Use the revision filter to find the matching change. |
| Verified or failed | The server checked specific inputs. Look for supplied values versus inspected files. A check may apply a saved rule without a separate lookup. |
| Same revision on two adapters | Both reported the same rule version in the same store. Adapter labels are server configuration, so SDK clients can also produce them. |
| Receipt ID | When logging succeeds, the corresponding tool result carries this random ID. Compare it with a visible tool card if the host exposes raw results. |

A lookup can be ignored. Check the visible answer independently. For a reversal, the second lookup should return a new revision. Never award transfer credit for screenshots alone, an explicit tool mention, or tool output produced by a test harness.

## Run a blind test

Open **Blind Test.command** or use the following in the kit folder.

```sh
/bin/sh ./doonce probe "Blind test.html"
```

The command temporarily directs compatible local MCP servers sharing this store to a private test database. It allows recall and draft verification only. Other MCP calls, including writes and exports, return a trial-in-progress error. Keep the terminal open. Avoid concurrent work. The normal CLI and older adapters still use their configured store.

1. Copy only the printed Mica prompt to a new chat. Enter its single percentage or UNKNOWN in Terminal. If the host returns multiple answers, record no single answer as UNKNOWN.
2. Do the same in a fresh chat after the program reverses the hidden definition. Keep the host and settings constant. Do not share the answer key or the report with the host.
3. Compare the two percentages with the independent key, the lookup receipts and the verified checks. The check requires the matching revision, sign-ups, selected denominator count and one-decimal result. The answers come from the operator. No transcript is read.

The order is random. The data support **73 ÷ 629 = 11.6%** or **73 ÷ 431 = 16.9%**. A single matching result may be a guess. A reversal with matching receipts gives stronger evidence. This test measures retrieval and verification of locally seeded preferences. Use the separate correction test to investigate capture. Neither establishes population-level reliability.

Press Ctrl-C to cancel. A ten-minute timeout or process exit releases the lock. The test directory is removed on normal exit. If the process is killed, an inactive temporary directory can remain. The report is a snapshot, and every run needs a fresh output filename.

## Reproduce without a chat account

```sh
/bin/sh ./doonce demo --output "Local evidence"
```

Open `Report.html`, `Activity.html` and `Blind.html` in the new folder. Two SDK clients invoke the packaged launchers. The demo checks a stale slide and an actual local ZIP, then tests both hidden definitions on supplied counts. It does not automate any AI client.

For a saved trace, run `/bin/sh ./doonce activity "Saved trace.html"`. This reads only the opt-in JSONL log. The bounded capture and the blind trial each have a separate temporary log. The [privacy guide](privacy.md) explains retention.

The [web control record](../evaluation/web-control.json) is a disconnected comparison. The method and offline replay are in [results](results.md). [OpenAI's web guidance](https://help.openai.com/en/articles/20001256-plugins-in-chatgpt) excludes desktop-only tools. There is no web bridge, tunnel or remote database in this build.
