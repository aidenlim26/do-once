import json
from pathlib import Path

from scripts.transport import client, roundtrip


def test_stdio_and_existing_contract(tmp_path):
    sessions = roundtrip(tmp_path)
    assert all(len(s["tools"]) == 7 for s in sessions)
    commands = [
        ("recall_preferences", {"task": "marking"}),
        (
            "update_preference",
            {
                "statement": "Put the score first",
                "request_id": "stale",
                "expected": {"mark.order": 1},
            },
        ),
        (
            "manage_preference",
            {
                "action": "forget",
                "key": "mark.order",
                "revision": 2,
                "request_id": "forget",
                "direct_request": True,
            },
        ),
    ]
    r = client(tmp_path / "shared store", "A", commands, schemas=True)
    assert r["calls"][1]["status"] == "conflict"
    assert r["calls"][2]["status"] == "forgotten"
    assert client(tmp_path / "shared store", "B", commands[:1])["calls"][0]["rules"] == []
    assert r["tools"] == json.loads((Path(__file__).parents[1] / "docs/tools.json").read_text())
    read = {t["name"] for t in r["tools"] if t["annotations"]["readOnlyHint"]}
    assert read == {
        "recall_preferences",
        "inspect_preferences",
        "verify_output",
        "inspect_delivery",
    }
