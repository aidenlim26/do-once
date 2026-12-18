"""Local protocol demonstration against both unpacked host bundles. No host automation."""

import argparse
import json
import os
import tempfile
import time
from pathlib import Path
from zipfile import ZipFile

from doonce import __version__, activity, diagnostics, pack, probe, store

from .fixtures import EXAMPLES, build
from .transport import client, roundtrip

ROOT = EXAMPLES.parent
RELEASE = ROOT if (ROOT / "server/lib").is_dir() else ROOT / "dist"


def launches(tmp, release=RELEASE):
    configs = []

    for host, pattern in (
        ("ChatGPT", f"DoOnce-{__version__}-ChatGPT.zip"),
        ("Claude", f"DoOnce-{__version__}-Claude.mcpb"),
    ):
        (path,) = release.glob(pattern)
        target = tmp / (host + " extension")
        with ZipFile(path) as z:
            for p in z.namelist():
                parts = Path(p)
                if parts.is_absolute() or ".." in parts.parts or "\\" in p:
                    raise ValueError("Invalid package path")
            z.extractall(target)
        if host == "ChatGPT":
            item = json.loads((target / "mcp.json").read_text())["mcpServers"]["doonce"]
            variable = "$" + "{PLUGIN_ROOT}"
        else:
            item = json.loads((target / "manifest.json").read_text())["server"]["mcp_config"]
            variable = "$" + "{__dirname}"
        command = item["command"]
        if not Path(command).is_file():
            raise SystemExit(
                "Install the Python.org macOS universal2 package for Python 3.13 first."
            )
        configs.append(
            dict(
                command=command,
                args=[x.replace(variable, str(target)) for x in item["args"]],
                cwd=item.get("cwd", str(tmp)).replace(variable, str(target)),
                adapter=item["env"]["DOONCE_CLIENT"],
            )
        )
    return configs


def blind_demo(output, configs):
    """SDK-only positive control. The reader only gets the rule via MCP."""
    base = store.root()

    def respond(number, deadline):
        adapter = configs[number - 1]

        def invoke(tool, **args):
            return client(base, "AB"[number - 1], [(tool, args)], **adapter)["calls"][0]

        lookup = invoke("recall_preferences", task="report", topics=["conversion"])
        (rule,) = lookup["rules"]
        assert rule["key"] == "report.definition"
        counts = dict(signups=73, unique_visitors=431, visits=629)
        answer = f"{100 * counts['signups'] / counts[rule['value']]:.1f}%"
        checked = invoke(
            "verify_output", check="conversion", draft=dict(candidate=answer, **counts)
        )
        assert checked["status"] == "verified"
        return answer

    info = probe.run(respond)
    assert all(r["correct"] and r["recalls"] and r["checks"] for r in info["rounds"])
    assert info["rounds"][0]["answer"] != info["rounds"][1]["answer"]
    activity.write(output / "Blind.html", info, "Synthetic SDK control · no desktop chats")


def demonstrate(tmp, output, configs):
    data = tmp / "private demonstration"
    os.environ["DOONCE_TEST_DIR"] = str(data)
    output.mkdir(parents=True, exist_ok=False)
    diagnostics.configure("on")
    trace = []

    def call(label, *steps):
        config = configs[0 if label == "A" else 1]
        start = time.perf_counter()
        batch = client(data, label, steps, **config)
        elapsed = round((time.perf_counter() - start) * 1000)
        trace.append(
            {
                "process": label,
                "adapter": config["adapter"],
                "elapsed_ms_including_start": elapsed,
                "protocol": batch["protocol"],
                "steps": [x[0] for x in steps],
                "receipts": batch["calls"],
            }
        )
        return batch["calls"]

    def say(line):
        print(line, flush=True)

    say("Synthetic MCP demonstration. A and B are independent local clients. No desktop chats.")
    save = "update_preference"
    recall = "recall_preferences"
    check = "inspect_delivery"
    initial = "Calculate conversion from sign-ups divided by unique visitors. Show one decimal place. Keep internal spreadsheets out of delivery ZIPs."
    first, group = call(
        "A",
        (save, dict(statement="Put the score first", request_id="initial")),
        (save, dict(statement=initial, request_id="conversion")),
    )
    assert first["status"] == "created" and group["status"] == "committed"
    revision = next(r["revision"] for r in group["rules"] if r["key"] == "report.definition")
    say("A saved score first, sign-ups per unique visitor, one decimal and spreadsheet exclusion.")
    stale = build(output / "Original", "24.0%")
    old = pack.stage(stale, False)["selection"]
    marks = [
        {"question": "Q" + str(i), "earned": a, "possible": b}
        for i, (a, b) in enumerate([(4, 5), (6, 8), (5, 7)], 1)
    ]

    def total(value, attempt):
        return "verify_output", {
            "check": "marks",
            "draft": {"items": marks, "candidate": value + "\nFeedback"},
            "attempt": attempt,
        }

    rules, wrong, good, graph, report, issue = call(
        "B",
        (recall, dict(task="marking")),
        total("17/20", 0),
        total("15/20", 1),
        (recall, dict(task="maths", topics=["graphs"])),
        (recall, dict(task="report", topics=["conversion"])),
        (check, dict(selection=old)),
    )
    assert rules["rules"][0]["value"] == "first" and not graph["rules"]
    assert (
        wrong["status"] == "failed"
        and wrong["expected"] == "15/20"
        and good["status"] == "verified"
    )
    assert any(r["revision"] == revision for r in report["rules"])
    error = issue["conversion"]
    assert (
        issue["status"] == "failed"
        and error["percentage_points"] == "+3.0"
        and not list(stale.glob("*.zip"))
    )
    say(
        "B recalled the rule. 17/20 failed. Earned 4 + 6 + 5 out of 5 + 8 + 7 gives 15/20. Recheck passed."
    )
    say("B returned no marking rule for the graph explanation.")
    say(
        f"B held the delivery. {error['location']} shows {error['actual']}. Expected {error['expected']} (84 / 400)."
    )
    # The fixture runner represents an authorised local edit. DoOnce never modifies an original.
    fixed = build(output / "Corrected", error["expected"])
    selection = pack.stage(fixed, True)["selection"]
    (preview,) = call("B", (check, dict(selection=selection, attempt=1)))
    assert preview["status"] == "verified"
    receipt, reverse = call(
        "B",
        (
            "export_pack",
            dict(
                selection=selection, preview_digest=preview["preview_digest"], direct_request=True
            ),
        ),
        (
            save,
            dict(
                statement="Use total visits as the denominator for campaign conversion.",
                request_id="reverse",
                expected={"report.definition": revision},
            ),
        ),
    )
    assert receipt["exported"] and reverse["status"] == "superseded"
    archive = fixed / receipt["location"]
    with ZipFile(archive) as z:
        assert set(z.namelist()) == {
            "Reports/Atlas_2026-12_Performance.pptx",
            "Supporting/Appendix.pdf",
        }
        assert z.testzip() is None
        for name in z.namelist():
            assert z.read(name) == (fixed / name).read_bytes()
    say(
        "Runner made a new deck and authorised local export. B verified 21.0% and reopened a two-file ZIP."
    )
    changed, invalid, forgot = call(
        "A",
        (recall, dict(task="report", topics=["conversion"])),
        (check, dict(selection=selection)),
        (
            "manage_preference",
            dict(
                key="mark.order",
                revision=1,
                action="forget",
                request_id="forget",
                direct_request=True,
            ),
        ),
    )
    assert changed["installation"] == rules["installation"]
    assert any(r["value"] == "visits" for r in changed["rules"])
    assert invalid["status"] == "failed" and invalid["conversion"]["expected"] == "16.8%"
    assert forgot["status"] == "forgotten"
    (empty,) = call("B", (recall, dict(task="marking")))
    assert empty["rules"] == []
    say("B changed to total visits. A rejected the former pass and required 16.8% (84 / 500).")
    say("A forgot the score rule. B found no rule. All local assertions passed.")
    (output / "receipts.json").write_text(json.dumps(trace, indent=2) + "\n")
    from .report import write_report

    diagnostics.configure("off")
    activity.write(
        output / "Activity.html",
        diagnostics.snapshot(),
        "Synthetic SDK demonstration · no desktop chats",
    )
    blind_demo(output, configs)
    say("Two isolated SDK rounds matched the hidden definitions and verified supplied counts.")
    write_report(output)
    return archive


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=("demo", "smoke"), nargs="?", default="demo")
    parser.add_argument(
        "--output", type=Path, help="Save synthetic files and receipts in a new directory"
    )
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="DoOnce package test ") as folder:
        tmp = Path(folder)
        configs = launches(tmp)
        if args.mode == "smoke":
            trace = roundtrip(tmp, *configs)
            assert trace[0]["calls"][0]["rules"][0]["source"] == "chatgpt-desktop"
            assert trace[1]["calls"][1]["rules"][0]["source"] == "claude-desktop"
            print(
                "PASS. Two packaged launchers, four SDK sessions, reversal, restart and isolation."
            )
            return
        target = args.output or tmp / "run"
        if target.exists():
            raise SystemExit("Choose a new output directory. Demo files are never overwritten.")
        archive = demonstrate(tmp, target, configs)
        if args.output:
            print("Synthetic evidence in", target.resolve())
            print("ZIP under the original definition:", archive.resolve())


if __name__ == "__main__":
    main()
