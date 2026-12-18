"""Offline report for the synthetic SDK run. Does not render or mimic any provider UI."""

import json
from html import escape
from pathlib import Path


def write_report(folder):
    folder = Path(folder)
    trace = json.loads((folder / "receipts.json").read_text())
    a, b, c, d, e, f = [batch["receipts"] for batch in trace]
    initial = b[-1]["conversion"]
    corrected = c[0]["conversion"]
    revised = e[1]["conversion"]
    total = b[2]
    archive = d[0]
    rows = []
    for label, r in (("Original", initial), ("Corrected", corrected), ("After reversal", revised)):
        source = r["source"]
        passed = r["status"] == "verified"
        verdict = "Verified" if passed else "Failed"
        cls = "good" if passed else "bad"
        rows.append(
            f'<tr><th scope="row">{label}</th><td>{source["numerator"]} / {source["denominator_count"]}</td>'
            f"<td>{escape(r['actual'])}</td><td><strong>{escape(r['expected'])}</strong></td>"
            f'<td class="{cls}">{verdict}</td></tr>'
        )
    files = "".join(
        f'<li><a href="Corrected/{escape(name)}">{escape(name)}</a> <small>{size:,} bytes</small></li>'
        for name, size in archive["actual"].items()
    )
    evidence = "".join(
        f"<details><summary>{n:02d} &nbsp; Client {batch['process']} &nbsp; / &nbsp; "
        f"{len(batch['steps'])} calls &nbsp; / &nbsp; {batch['elapsed_ms_including_start']:,} ms</summary>"
        f"<pre>{escape(json.dumps(batch, indent=2))}</pre></details>"
        for n, batch in enumerate(trace, 1)
    )
    body = f"""<!doctype html><html lang="en"><head><meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
<title>DoOnce • Atlas test run</title>
<style>
*{{box-sizing:border-box}} body{{margin:0;font:17px/1.55 -apple-system,BlinkMacSystemFont,Arial,sans-serif;color:#163039;background:#faf9f3}}
header{{background:#122c38;color:white;padding:42px 0 52px}} main,header div{{width:min(890px,88%);margin:auto}}
h1,h2{{font-family:Georgia,serif;letter-spacing:-.034em;line-height:1.08;font-weight:normal}}
h1{{font-size:clamp(38px,6vw,68px);margin:28px 0 20px}} h2{{font-size:clamp(26px,4vw,38px);margin:0 0 15px}}
header strong,section>small{{font:700 13px ui-monospace,monospace;text-transform:uppercase;letter-spacing:1.4px;color:#83e8cf}}
section>small{{color:#11665b;display:block;margin-bottom:12px}}header p{{color:#d9e8e9;margin:0;max-width:67ch}}
section{{padding:38px 0;border-bottom:1px solid #c3d1cb}}p{{max-width:73ch}}a,.good{{color:#006350}}a{{text-underline-offset:4px}}.bad{{color:#a6391b}}
table{{width:100%;border-collapse:collapse;text-align:right;font-variant-numeric:tabular-nums;white-space:nowrap}}td,th{{padding:12px 8px;border-bottom:1px solid #cad6d1}}th:first-child{{padding-left:0;text-align:left}}
thead th{{font-size:14px;color:#485e62}}td:last-child{{font-weight:bold}}.scroll{{overflow:auto}}.links{{display:flex;gap:1.3em;flex-wrap:wrap}}
li,small,code{{overflow-wrap:anywhere}}li{{margin-bottom:.5em}}li small{{color:#485e62}}ul{{padding-left:1.1em}}
summary{{cursor:pointer;color:#005a4f;padding:8px 0}}pre{{font-size:14px;white-space:pre-wrap;overflow-wrap:anywhere;padding:18px;background:#ebf1ed}}
footer{{padding:28px 0 55px}}@media(max-width:600px){{body{{font-size:16px}}td,th{{font-size:14px;padding:10px 6px}}header{{padding:32px 0}}}}
@media(max-width:525px){{.scroll th,.scroll td{{white-space:normal;font-size:13px;padding:10px 3px;line-height:1.25}}.scroll th:first-child{{padding-left:0}}.scroll td:last-child{{padding-right:0}}header strong{{letter-spacing:1px;font-size:11px}}}}
</style></head><body><header><div><strong>DoOnce &nbsp; / &nbsp; Local MCP demonstration</strong>
<h1>One slide, two definitions</h1>
<p>Two SDK clients ran the packaged servers with synthetic data. Neither desktop chat app participated. This run tests transfer and verification. Automatic tool selection remains untested.</p></div></header>
<main>
<section><small>01 &nbsp; / &nbsp; Atlas campaign</small><h2>Slide {initial["slide"]} overstated conversion by {initial["percentage_points"].lstrip("+")} percentage points</h2>
<p>Client A set the denominator to unique visitors. Client B read that preference and checked the slide against row {initial["source"]["row"]} of the CSV. The runner made a corrected copy. B later switched the denominator to total visits, so A rejected the earlier result.</p>
<div class="scroll" tabindex="0" aria-label="Campaign checks"><table><thead><tr><th>Version</th><th>Sign-ups / base</th><th>Slide</th><th>Expected</th><th>Check</th></tr></thead>
<tbody>{"".join(rows)}</tbody></table></div>
<p class="links"><a href="Original/Reports/Atlas_2026-12_Performance.pptx">Original slides</a><a href="Original/campaign.csv">Source CSV</a><a href="Corrected/Reports/Atlas_2026-12_Performance.pptx">Corrected copy</a></p></section>
<section><small>02 &nbsp; / &nbsp; Local export</small><h2>The ZIP contained exactly {len(archive["actual"])} files</h2>
<p>The runner explicitly authorised export under the first definition. The server reopened the ZIP and compared each file byte for byte. A later preference change left this historical ZIP intact.</p>
<ul>{files}</ul><p><a href="Corrected/{escape(archive["location"])}">Open the first-definition ZIP</a> &nbsp; {archive["bytes"]:,} bytes</p>
<details><summary>Archive SHA-256</summary><code>{archive["sha256"]}</code></details></section>
<section><small>03 &nbsp; / &nbsp; Marking</small><h2>{escape(b[1]["actual"])} failed. {escape(total["actual"])} passed.</h2>
<p>A saved “{escape(a[0]["rules"][0]["rule"])}” B retrieved revision {b[0]["rules"][0]["revision"]}. The earned marks were 4 + 6 + 5. The possible marks were 5 + 8 + 7. This confirms the supplied arithmetic only.</p>
<p>B received {len(b[3]["rules"])} marking rules for the graph explanation. After A forgot the rule, B found {len(f[0]["rules"])} active marking rules.</p></section>
<section><small>04 &nbsp; / &nbsp; Evidence</small><h2>{len(trace)} independent sessions</h2>
<p>Expand a session for actual tool receipts. Timings include process startup. The client labels identify test programs.</p>
{evidence}</section><footer><a href="receipts.json">All receipts as JSON</a> · <a href="Activity.html">Connector activity</a> · <a href="Blind.html">Blind test</a></footer></main></body></html>"""
    (folder / "Report.html").write_text(body, encoding="utf-8")
