# Desktop compatibility

Inventory on 18 December 2026, macOS 27.0.1 (26A434), Apple Silicon. Checked application bundles in /Applications and ~/Applications with find and read the ChatGPT Info.plist. No private chats, host profiles, live permissions or client settings accessed. Account, plan, execution mode, network and native memory settings unknown. No authorised synthetic profile provided.

| Ordinary surface | App installed | Adapter installed | Discoverable | Explicit call | Natural invocation | Transfer, file access, recheck | Blocked or untested |
|---|---|---|---|---|---|---|---|
| ChatGPT Desktop Chat | 26.1215.22330 (43690), com.openai.codex | No | Untested | Untested | Untested | Untested | Need an authorised test profile, plugin installation and locally executed ordinary thread. Unsupported on cloud-only threads. |
| Claude Desktop Chat | No app in either location | No | Untested | Untested | Untested | Untested | Blocked by missing desktop app and test account. Claude Code URL Handler is a different app. |

[OpenAI's local plugin guidance](https://developers.openai.com/plugins/deploy/desktop-only) limits local MCP to locally executed threads and directory submission to approved partners. [ChatGPT availability](https://help.openai.com/en/articles/20001256-plugins-in-chatgpt) depends on account and workspace. [Portable packaging](https://developers.openai.com/plugins/build/plugins) is distinct from installation.

[Claude's direct extension setup](https://support.claude.com/en/articles/10949351-getting-started-with-local-mcp-servers-on-claude-desktop) documents custom MCPB installation. A [plugin referencing local MCP](https://support.claude.com/en/articles/11725091-when-to-use-desktop-and-web-connectors) is limited to other modes. Use the [direct Python bundle format](https://github.com/modelcontextprotocol/mcpb/blob/main/MANIFEST.md).

No Work, Cowork, Code, Codex, proxy, hooks or project instruction fallback. A local MCP client can prove transport and shared storage only. Nothing here establishes ordinary-chat discovery, automatic selection, identical sandbox homes, access to a remote attachment, final reply verification or time saved.

## Local test evidence

| Layer | ChatGPT adapter | Claude adapter |
|---|---|---|
| Package format | Agent Plugins 1.0.0, root plugin.json, mcp.json, skill | Direct Python MCPB 0.4 |
| Validation | Both published JSON schemas, file checks and ZIP CRC | Official MCPB CLI 2.1.2 manifest validation, file checks and ZIP CRC |
| Runtime | Python.org framework 3.13.1, arm64, vendored dependencies | Same |
| Local discovery | SDK client listed seven tools | SDK client listed seven tools |
| Local calls | Saved preferences, checked a changed rule, forgot a preference | Recalled, checked, exported and reversed |
| Shared store | Matching ID under isolated test root | Matching ID under isolated test root |
| Distribution | Unsigned, unreviewed, local catalog available | Unsigned, unreviewed, direct extension |

The local harness starts the exact command and arguments in each manifest. It expands the directory placeholder and supplies the isolated data root. Client A and B are SDK programs. The test cannot prove whether a real host forwards the same environment, sandbox or tool descriptions. Host file access, prompts, spontaneous capture, automatic lookup and final reply checks remain unmeasured.

Use [installation steps](install.md) for a clean authorised trial. The [Python SDK](https://py.sdk.modelcontextprotocol.io/get-started/first-steps/) negotiated protocol 2025-11-25 in this build. This is the observed protocol, without a claim of supporting all revisions of the [MCP specification](https://modelcontextprotocol.io/specification/latest).
