"""Replay the two manually observed percentages through packaged SDK clients, offline."""

import json
import tempfile
from pathlib import Path

from doonce import activity, diagnostics, store

from .demo import ROOT, launches
from .transport import client


def replay(base):
    record = json.loads((ROOT / "evaluation/web-control.json").read_text())
    configs = launches(base)
    data = base / "Web answer replay"
    with store.using(data):
        diagnostics.configure("on")
        for i, trial in enumerate(record["rounds"]):
            definition = trial["definition"].replace("_", " ")
            (update,) = client(
                data,
                "A",
                [
                    (
                        "update_preference",
                        {
                            "statement": f"Use {definition} as the denominator for campaign conversion.",
                            "expected": {"report.definition": i},
                            "request_id": f"control-{i}",
                        },
                    )
                ],
                **configs[i],
            )["calls"]
            assert update["status"] == ("created" if not i else "superseded")
            lookup, check = client(
                data,
                "B",
                [
                    ("recall_preferences", {"task": "report", "topics": ["conversion"]}),
                    (
                        "verify_output",
                        {
                            "check": "conversion",
                            "draft": {"candidate": trial["answer"], **record["counts"]},
                        },
                    ),
                ],
                **configs[1 - i],
            )["calls"]
            assert lookup["rules"][0]["value"] == trial["definition"]
            assert check["rule_revisions"] == {"report.definition": i + 1}
            assert check["expected"] == trial["expected"]
            assert check["status"] == (
                "verified" if trial["expected"] == trial["answer"] else "failed"
            )
            print(
                f"Offline r{i + 1} · {definition} · entered {check['actual']} · expected {check['expected']} · {check['status']}"
            )
        diagnostics.configure("off")
        return diagnostics.snapshot()


if __name__ == "__main__":
    import argparse

    cli = argparse.ArgumentParser()
    cli.add_argument("--output", type=Path)
    args = cli.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        events = replay(Path(folder))
        if args.output:
            activity.write(
                args.output, events, "Offline SDK replay of two web answers · no live connection"
            )
