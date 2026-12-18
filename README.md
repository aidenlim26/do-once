# DoOnce

A local MCP connector for corrections you want to keep and work you can check. This macOS alpha targets ordinary ChatGPT and Claude desktop conversations.

**What works today** — Two independent MCP clients can launch the packaged servers, share one SQLite store, reverse a rule, detect a stale PowerPoint metric and rebuild a checked ZIP. Both adapters are unsigned. Neither has a verified ordinary-chat session. The host chooses when to call a tool.

## Run the demonstration

Unpack `DoOnce-0.1.0-macOS-arm64.zip` on Apple Silicon with the Python.org 3.13 framework installed. Open Terminal in the unpacked folder. The kit includes the Python dependencies.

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

Working title and release candidate only. No public distribution or project licence has been approved.
