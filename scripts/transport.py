"""Exercise distinct SDK client processes, each with its own server."""

import json
import subprocess
import sys
import tempfile
from pathlib import Path


def client(directory, label, steps, **extra):
    job = dict(directory=str(directory), client=label, steps=steps, **extra)
    raw = subprocess.check_output(
        [
            sys.executable,
            *(
                ["-I", "-S"]
                if (Path(__file__).resolve().parents[1] / "server/lib").is_dir()
                else []
            ),
            "-B",
            str(Path(__file__).with_name("client.py")),
        ],
        text=True,
        input=json.dumps(job),
        timeout=40,
    )
    return json.loads(raw)


def roundtrip(base, a=None, b=None):
    shared = base / "shared store"
    recall = ("recall_preferences", {"task": "marking"})

    def put(value, revision):
        return "update_preference", dict(
            statement="Put the score " + value, request_id=value, expected={"mark.order": revision}
        )

    trace = [
        client(shared, "A", [put("first", 0), recall], **(a or {})),
        client(shared, "B", [recall, put("last", 1)], **(b or {})),
        client(shared, "A", [recall], **(a or {})),
        client(base / "separate", "B", [recall], **(b or {})),
    ]
    first, second, again, isolated = [x["calls"] for x in trace]
    assert [r["rules"][0]["value"] for r in first + second + again] == [
        "first",
        "first",
        "first",
        "last",
        "last",
    ]
    assert (
        first[1]["installation"]
        == second[0]["installation"]
        == again[0]["installation"]
        != isolated[0]["installation"]
    )
    assert isolated[0]["rules"] == []
    return trace


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="DoOnce test ") as folder:
        print(json.dumps(roundtrip(Path(folder)), indent=2))
