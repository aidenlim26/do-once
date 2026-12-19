# Development

## Mac companion

Use [the local build and test commands](companion/README.md#build-locally). Keep the automatic Mac and Chrome paths on the same local Swift engine. Exercise scoped detection, send confirmation, interruptions, role boundaries, no-rule controls and reversal with temporary profiles. Report synthetic coverage separately from observed live interactions. The standard kit contains the menu bar helper and the Chrome installation folder. The legacy offline editor remains a source-only regression target.

## MCP connector

Use a clean checkout, CPython 3.13, uv and Node with npm. The host adapters target macOS arm64. The source tests need no desktop chat account. Run from the source directory.

```sh
uv sync --frozen --no-editable --python 3.13
npm ci --ignore-scripts --no-audit --no-fund
.venv/bin/python -B -m pytest -q
.venv/bin/ruff check src tests scripts adapters
.venv/bin/ruff format --check src tests scripts adapters
.venv/bin/python -B scripts/transport.py
.venv/bin/python -B -m scripts.schema
.venv/bin/python -B -m scripts.benchmark
.venv/bin/python -B -m scripts.defects
.venv/bin/python -B -m scripts.build
.venv/bin/python -B -m scripts.verify_release
.venv/bin/python -B -m scripts.replay_web
.venv/bin/python -B -m scripts.demo demo
```

The non-editable install avoids a macOS failure where Python skips a hidden path file. After edits to src, run `uv sync --frozen --no-editable --reinstall-package doonce` before retesting the wheel.

The build installs no client. Both archives contain the same production source and dependencies resolved from the lockfile. Python 3.13 from Python.org must also exist at the framework path for packaged tests. The release checker unpacks each package, substitutes the documented placeholders, runs the real launch commands and exercises an isolated home. It tests a second installation path against the same test store.

Update the generated tool contract when signatures change. Keep the protocol trace synthetic. Run the fixed cases before expanding the grammar. Report the original score and the post-tuning score separately. Keep holdouts out of training. Do not fill the ordinary-chat log from SDK tests.

The checked-in PowerPoint seed is synthetic. `scripts/fixtures.py` regenerates variants offline from it. `scripts/seed.mjs` records the one-time source for the original seed in an authoring environment with `@oai/artifact-tool`. It runs outside the normal build. The saved raster of slide 7 is the unsupported screenshot fixture. `scripts/appendix.py` reproduces the one-page appendix with ReportLab. Tests inspect OOXML with lxml and the PDF with pypdf.

For a new check, include one known pass, one seeded error and one inaccessible input. Bound every parser and keep user documents out of source control. No hooks, credentials, real conversations, personal paths or automatic permission changes. The project licence remains open for the owner. [MIT](https://opensource.org/license/mit) is proposed for review. Dependency notices stay with the bundled libraries.
