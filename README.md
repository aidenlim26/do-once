# DoOnce

DoOnce learns corrections on your Mac and applies them to future AI replies. Edit a score, sign-off or spelling in the local result. Choose whether to keep the change. On the next reply, DoOnce applies relevant preferences and rechecks the text before offering a checked copy.

## Start with the Mac companion · 0.4.0

**DoOnce** is the Mac menu bar companion. In **Overview → Try a sample chat**, test a wrong total, a quick send and a missing row without an account or permissions. For ordinary chat, choose individual apps in **Apps & privacy** and inspect the evidence in **Activity**. Confirmed corrections, visible instructions, automatic answer matching and one unsent follow-up are experimental in native ChatGPT, Claude and Gemini. Mac controls and synthetic conversations have been tested. A live conversation in those providers remains unverified.

**DoOnce Offline** offers the strongest isolation. It runs in App Sandbox with no network client or server entitlement. Paste a reply from any provider or invoke the clipboard check from the menu bar. Both use local dictionaries. Neither needs MCP, an account, a backend or a Python installation.

[Install and run the demo](companion/README.md) · [Privacy and data locations](companion/PRIVACY.md) · [Tests and limits](companion/VERIFICATION.md)

To teach a change you made in a different editor, first send the original text through **Services → Check reply with DoOnce**. Select your revised version in that editor, choose **Compare my edit with DoOnce** and review the suggested change before saving. No background clipboard access is needed. The [sample replies](companion/Resources/Try%20It) use fictional scores.

Try **Conversion rate** in the demo. With the same 16.9% answer on the left, switch the local denominator between 629 visits and 431 unique visitors. The checked copy switches between 11.6% and 16.9%. No AI provider is involved.

Only supported checks in a DoOnce handoff are enforceable. Provider responses and ordinary Copy or Send remain under the host’s control. The companion cannot guarantee automatic invocation, model compliance or factual accuracy for arbitrary text.

## Earlier MCP connector · 0.2.0

This separate macOS alpha targets ordinary ChatGPT and Claude desktop conversations. The following instructions apply to that connector.

**What works today** — Two independent MCP clients can launch the packaged servers, share one SQLite store, reverse a rule, detect a stale PowerPoint metric and rebuild a checked ZIP. Both adapters are unsigned. Neither has a verified ordinary-chat session. The host chooses when to call a tool.

## See whether the connector actually ran

Open **Check Activity.command** in the 0.2.0 kit for a timed local receipt dashboard. Open **Blind Test.command** to change a hidden conversion rule between two identical prompts without modifying your preferences. Both need matching 0.2.0 adapters to observe a real desktop client. [Follow the test and read the evidence](docs/attribution.md).

In two fresh ChatGPT web chats the same prompt returned **16.9%** twice. The hidden definitions required **11.6%** and **16.9%**. The website had no connection to the local trial store. A separate offline replay rejected the first result and verified the second. [Results and boundaries](docs/results.md).

## Run the demonstration

Unpack `DoOnce-0.2.0-macOS-arm64.zip` on Apple Silicon with the Python.org 3.13 framework installed. Open Terminal in the unpacked folder. The kit includes the Python dependencies.

```sh
/bin/sh ./doonce smoke
/bin/sh ./doonce demo --output "$PWD/Atlas demonstration"
/bin/sh ./doonce benchmark
```

Use a new output directory. Open `Report.html` inside it for the results, slides, archive and expandable receipts. For a disposable run, omit `--output` or open `Demo.command`. These commands use test data. They leave chat apps and the real preference store alone. To build the kit from source, see [Contributing](CONTRIBUTING.md).

| Stage | What to look for |
|---|---|
| Learn | Client A stores score first, a conversion formula, precision and an exclusion. |
| Recall | Client B receives the marking rule. The graph task receives none. |
| Check | The three components sum to 15/20. A claim of 17/20 fails. |
| Inspect slide 7 | The draft shows 24.0%. CSV row 2 gives 84 ÷ 400 = 21.0%. |
| Repair and deliver | The runner creates a corrected copy. DoOnce checks it and audits the two approved ZIP entries. |
| Reverse | B changes the denominator to 500 visits. A now requires 16.8% and rejects the earlier result. |
| Forget | A forgets the marking rule. B confirms its removal. |

`receipts.json` contains the local SDK calls and their results. The ZIP demonstrates the first definition. Changing a rule does not rewrite a previous delivery.

## How it works

```text
ChatGPT local plugin ── stdio ── DoOnce process ──┐
                                                  ├── Local SQLite store
Claude direct MCPB ──── stdio ── DoOnce process ──┘
                                     │
                          User-selected campaign folder
                            CSV + PPTX + appendix
                                     │
                              Check → ZIP audit
```

A direct instruction such as “Stop putting the score at the end” can become a relevant default across connected clients. “Just this once” leaves the default alone. A preference can guide language or formatting. It grants no file or delivery permission.

The supported English grammar is finite. Short paragraphs and style are guidance. The checker verifies explicit mark totals, required headings, a labelled conversion rate, filename previews and ZIP membership. It cannot see an unsent draft, read a remote-only file or guarantee the assistant keeps a checked answer unchanged.

## Guides

- [Installation, controls, troubleshooting and removal](docs/install.md)
- [Desktop compatibility](docs/compatibility.md) and [measured results](docs/results.md)
- [Data handling and limitations](docs/privacy.md)
- [MCP examples](docs/tools.md) and [machine-readable schemas](docs/tools.json)
- [Supported preferences](docs/preferences.md) and [demonstration outline](docs/demo.md)
- [Ordinary-chat trial protocol](evaluation/README.md)

This is an unsigned alpha. The project licence remains undecided.
