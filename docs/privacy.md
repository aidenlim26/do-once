# Data handling

This page covers the 0.2 MCP connector. See the [0.3 Mac companion guide](../companion/PRIVACY.md) for the standalone apps.

DoOnce starts when a desktop client launches the local stdio server or you run a command. It has no web listener, separate account, analytics endpoint, scheduler, keyboard access, screen capture, transcript import, vault reader or automatic upload.

## What stays on the Mac

| Location under the current user's Library/Application Support/DoOnce | Contents |
|---|---|
| `rules.sqlite3` | Random installation ID, store-wide revision counter, typed values, pause state, source label, timestamp and revision history. Hashed request IDs prevent replay. |
| Feedback table in that database | Indices into a fixed public vocabulary and event labels. These are lossy signals and can reveal topics. The learner runs offline for evaluation. It cannot save a rule or grant authority. |
| `Selections/` | Explicitly granted folder path, device and inode, manifest fingerprint, optional calculation overrides and whether local export was allowed. A grant stays active until revoked or removed. |
| `trace.enabled` and `events.jsonl` | Off by default. Optional local tool receipts contain time, timing, adapter label, version, tool name, random receipt ID, status, issue code, evidence basis and revision numbers. Logging stops around 1 MiB. Switching it off leaves the file for review. |

**Optional diagnostics.** Check Activity records tool metadata into a temporary capture directory for up to ten minutes. Blind Test creates a temporary isolated database and log. A boolean marker identifies a matching synthetic calculation only during that test. The operator enters percentages or UNKNOWN. The generated HTML report retains these entries, expected synthetic values and tool metadata until you remove it. Reports are private files with no external scripts or requests. A trace already enabled independently stays enabled.

The commands use a private `probe.lock` file and a process lock. The file can remain after exit. Its presence does not activate a test. After abnormal termination, unused `probe-*` or `capture-*` folders may remain under the data root. Close pending work before a test. When no session is running you can remove leftover test directories. Do not delete a live lock. If a permanent log is full, turn tracing off and move the old JSONL file to a private archive before restarting it.

The application requests mode 0700 for its root and 0600 for the database and grant files. It refuses unsafe ownership and symlinks at the storage boundary. It uses standard SQLite without application-level encryption. The signed-in OS user and software with equivalent access can read or change this data. Host sandbox rules can prevent two apps from seeing the same directory.

DoOnce stores no raw preference statements, attachments, contacts or model reasoning in SQLite. File checkers process selected bytes in memory. An export uses a temporary file in the selected folder, then links the checked bytes under a fresh name. No overwrite, automatic transmission or renaming of originals. An abrupt process kill may leave an incomplete hidden temporary file. Review any such files before cleanup.

## What the host sees

Hosts choose the tools, statement, labels and candidate they pass. They see the returned rule summaries, evidence, chosen filenames, source counts, checksums and tool receipts. A connected provider may process these online. A selection ID is a capability. Share it only with a host authorised to inspect the named files. No tool accepts an arbitrary path, grants a folder or changes host permissions.

Host and shell history, provider retention, backups, exported JSON and synthetic demo receipts are separate. Avoid passing secrets even to the CLI. A host that misrepresents a quoted instruction as a direct standalone correction can create an unwanted preference. The server cannot independently recover the original user's wording. Inspect, pause, undo or forget it. Keep host confirmation policies for changes and exports.

## Deletion and limits

Forget removes current and past values, linked feature rows, request fingerprints and key associations in one transaction. Only spent request ID hashes, a generic forget marker and the monotonic counter can survive. An old replay cannot restore a forgotten rule. SQLite secure deletion reduces residual data. It cannot erase snapshots, filesystem journals, SSD history or backups. Revoking a selection removes its local grant without touching source files or archives.

A verified check covers only the named claim and inspected version. No OCR, hidden-object review, chart validation, full PDF parsing, macro safety assurance or metadata sanitisation. ZIP verification checks names, sizes, exact payloads and the campaign binding. A named PDF must have a PDF header and trailer. Review sensitive material separately.

The reader limits the CSV to 1 MB and 10,000 data rows, a ZIP to 20 MB, expanded bytes to 32 MB, compression ratio to 200, member count to 512, presentation order to 100 slides and individual XML parts to 1 MB and 20,000 nodes. Time checks run between entries and slides. These are cooperative safeguards, not an OS resource sandbox. Archives are inspected in memory without extracting untrusted input.
