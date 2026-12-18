"""A private, portable HTML snapshot. No server, SDK or network access in the view."""

import os
from datetime import datetime
from html import escape
from pathlib import Path

from . import diagnostics, probe

STAGES = {
    "update_preference": "Save",
    "manage_preference": "Manage",
    "recall_preferences": "Recall",
    "inspect_preferences": "Inspect",
    "verify_output": "Check",
    "inspect_delivery": "Check",
    "export_pack": "Export",
}
CSS = """
*{box-sizing:border-box}body{margin:0;background:#f5f6f1;color:#172d2b;font:15px/1.5 system-ui,sans-serif}
main{max-width:1090px;margin:auto;padding:30px 26px 60px}header,.bar,.tools{display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap}
header{border-bottom:1px solid #cdd6ce;padding-bottom:20px;margin-bottom:36px}header b{font-size:19px;letter-spacing:-.7px}
header b:before{content:'✓';background:#155647;color:white;display:inline-block;border-radius:9px;padding:1px 8px;margin-right:10px}
small,label,footer{color:#4b635d;font-size:13px}h1,h2,p{margin:0 0 10px}h1{font-size:clamp(27px,5vw,42px);letter-spacing:-.045em;line-height:1.13}
h2{font-size:21px;letter-spacing:-.6px}p{max-width:75ch}section,.grid{margin:24px 0}
.panel,article{border:1px solid #d6ded5;border-radius:16px;background:#fff;padding:21px}
.grid{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}article strong{font-size:34px;display:block;letter-spacing:-1px}
article small{display:block;font-weight:600}article span{font-size:12px;color:#536962}
.tag{display:inline-block;background:#e9efeb;padding:4px 9px;border-radius:7px;font-size:12px;font-weight:650}
.good{color:#08513b;background:#d5f4df}.bad{color:#842b16;background:#ffe7dc}.soft{background:#fff0c7;color:#644510}
select{border:1px solid #bccbc1;background:white;color:#203832;border-radius:8px;font:inherit;padding:7px}
label{display:flex;gap:7px;align-items:center}.scroll{overflow:auto}table{border-collapse:collapse;width:100%;white-space:nowrap;text-align:left;font-size:14px}
th,td{padding:13px 12px;border-bottom:1px solid #e3e8e3}th{font-size:12px;color:#516962}
td:first-child,th:first-child{padding-left:0}td small{display:block;font-size:12px}code{font:12px ui-monospace,monospace}
blockquote{border-left:3px solid #4a957c;margin:16px 0;padding:0 16px;max-width:80ch}footer{margin-top:22px}
[hidden]{display:none!important}.notice{margin-top:14px;padding:14px;border-radius:8px}.empty{padding:25px 0 8px}
@media(max-width:720px){main{padding:20px 14px}.grid{grid-template-columns:1fr 1fr;gap:8px}.panel,article{padding:14px}header{margin-bottom:24px}.tools{gap:8px}}
@media print{body{background:white}.tools{display:none}.scroll{overflow:visible}table{font-size:10px}td{padding:6px}}
"""
JS = """
const stage=document.querySelector('#stage'), revision=document.querySelector('#revision');
function filter(){
 let count=0;
 for(const row of document.querySelectorAll('#log tr')){
  row.hidden=(stage.value && row.dataset.stage!==stage.value) ||
     (revision.value && !row.dataset.rev.split(' ').includes(revision.value));
  if(!row.hidden) count++;
 }
 document.querySelector('output').textContent=count+' visible';
}
stage.onchange=revision.onchange=filter;filter();
"""


def options(items):
    return "".join(f"<option>{escape(str(x))}</option>" for x in items)


def row(event):
    stage = STAGES[event["tool"]]
    revs = " ".join(f"r{x}" for x in event["revisions"])
    status = event["status"]
    if stage == "Recall" and status == "ok":
        status = "matched" if revs else "no match"
    tone = (
        "good"
        if status in {"verified", "created", "superseded", "matched", "committed"}
        else (
            "bad"
            if status in {"failed", "rejected", "error", "conflict"}
            else "soft"
            if status in {"unable_to_verify", "no match"}
            else ""
        )
    )
    at = datetime.fromtimestamp(event["utc"]).astimezone()
    detail = " · ".join(str(event[k]).replace("_", " ") for k in ("code", "basis") if event.get(k))
    return f"""<tr data-stage="{stage}" data-rev="{revs}">
<td>{at:%H:%M:%S}<small>{at:%d %b %Y}</small></td>
<td><b>{stage}</b><small>{escape(event["tool"])}</small></td>
<td>{escape(event["client"])}<small>{escape(event.get("version", "legacy"))}</small></td>
<td><span class="tag {tone}">{escape(status)}</span><small>{escape(detail)}</small></td>
<td>{revs or "—"}</td><td>{event["ms"]:.2f} ms<small><code>{escape(event.get("id", "—"))}</code></small></td></tr>"""


def scores(rounds):
    body = ""
    for item in rounds:
        read = "Matched" if item["recalls"] else "No receipt"
        check = "Verified" if item["checks"] else "No receipt"
        result = "Correct" if item["correct"] else "No match"
        body += f"""<tr><td>r{item["revision"]}</td><td>{escape(item["answer"])}</td>
<td>{item["expected"]}</td><td>{result}</td><td>{read}</td><td>{check}</td></tr>"""
    return f"""<section class="panel"><h2>Same prompt, different rule</h2>
<blockquote>{escape(probe.PROMPT)}</blockquote><div class="scroll"><table><thead><tr><th>Rule</th>
<th>Entered</th><th>Expected</th><th>Answer</th><th>Lookup</th><th>Count check</th></tr></thead>
<tbody>{body}</tbody></table></div>
<p class="notice">The test supplied the two rules locally. The answer column scores the entered percentage.
A lookup needs the matching revision. A count check also needs the correct Mica inputs.
These receipts do not identify a chat or establish what caused a reply.</p></section>"""


def render(info, source):
    events = info["events"]
    rounds = info.get("rounds")
    saves = 0
    matched = checks = failures = 0
    for e in events:
        stage = STAGES[e["tool"]]
        if stage == "Save" and e["status"] in {"created", "superseded", "committed"}:
            saves += 1
        if stage == "Recall" and e["status"] == "ok" and e["revisions"]:
            matched += 1
        if stage in {"Check", "Export"}:
            checks += e["status"] == "verified"
            failures += e["status"] == "failed"
    heading = "Blind test results" if rounds else "Connector activity"
    description = (
        "Compare the answer with the evidence for each round."
        if rounds
        else "Follow a revision from a saved correction to a lookup and a check. A match alone cannot prove the assistant followed the rule."
    )
    cards = "".join(
        f"<article><small>{label}</small><strong>{value}</strong><span>{note}</span></article>"
        for label, value, note in [
            ("Saves", saves, "Created or changed"),
            ("Lookups", matched, "Returned a rule"),
            ("Verified", checks, "Checks that passed"),
            ("Failed", failures, "Checks with discrepancies"),
        ]
    )
    status = (
        "Trial finished"
        if rounds
        else ("Trace on at capture" if info["enabled"] else "Trace off at capture")
    )
    message = ""
    if info["skipped"] or info["full"]:
        message = (
            f'<p class="notice soft">Incomplete trace · {info["skipped"]} unreadable records. '
            + ("Log limit reached. " if info["full"] else "")
            + "See the privacy guide.</p>"
        )
    if not events:
        message += '<p class="notice soft">No tool receipts recorded. A correct answer could come from the host alone.</p>'
    revs = sorted({i for e in events for i in e["revisions"]})
    stages = sorted({STAGES[e["tool"]] for e in events})
    rows = "".join(row(e) for e in reversed(events))
    return f"""<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
<title>{heading} · DoOnce</title><style>{CSS}</style><main>
<header><b>DoOnce</b><small>Local snapshot · {datetime.now().astimezone():%d %b %Y · %H:%M:%S %Z}</small></header>
<div class="bar"><h1>{heading}</h1><span class="tag">{status}</span></div>
<p><b>{escape(source)}</b></p><p>{description}</p>{message}
{scores(rounds) if rounds else ""}<div class="grid">{cards}</div>
<section class="panel"><div class="bar"><h2>Tool receipts</h2><div class="tools">
<label>Step <select id="stage"><option value="">All steps</option>{options(stages)}</select></label>
<label>Revision <select id="revision"><option value="">All rules</option>{options("r" + str(r) for r in revs)}</select></label>
<output aria-live="polite"></output></div></div>
<div class="scroll" tabindex="0" role="region" aria-label="Tool receipts"><table><thead><tr><th>Local time</th><th>Step</th>
<th>Adapter</th><th>Result</th><th>Revision</th><th>Duration / ID</th></tr></thead>
<tbody id="log">{rows}</tbody></table></div>
<small>Newest first · Adapter labels come from server configuration. They cannot authenticate a provider or identify an individual chat.</small></section>
<footer>Snapshot only. Re-run the activity command to see new receipts. Counts reflect recorded calls, including retries.
No chat text, files or saved preference values are included in the receipt log.</footer></main><script>{JS}</script></html>"""


def write(path: Path, info=None, source="Local MCP log"):
    data = diagnostics.snapshot() if info is None else info
    page = render(data, source)
    with open(path, "x", encoding="utf-8", opener=lambda p, flags: os.open(p, flags, 0o600)) as f:
        f.write(page)
    return dict(
        file=str(path.resolve()),
        receipts=len(data["events"]),
        skipped=data["skipped"],
        full=data["full"],
    )
