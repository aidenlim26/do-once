import os
import subprocess
import sys

import pytest

from doonce import activity, diagnostics, preferences, probe, server, store
from scripts.transport import client


def test_trial_routes_other_processes_only():
    base = store.root()
    preferences.update("Put the score first", "one", {}, "test")
    before = store.read()

    def answer(number, deadline):
        label = "A" if number == 1 else "B"
        no, blocked, lookup = client(
            base,
            label,
            [
                ("recall_preferences", dict(task="marking")),
                ("update_preference", dict(statement="Put the score last", request_id="x")),
                ("recall_preferences", dict(task="report", topics=["conversion"])),
            ],
        )["calls"]
        assert no["rules"] == [] and no["installation"] != before[0]
        assert blocked["code"] == "probe_active"
        rate = probe.RATES[lookup["rules"][0]["value"]]
        result = client(
            base,
            label,
            [
                (
                    "verify_output",
                    dict(
                        check="conversion",
                        draft=dict(candidate=rate, signups=73, unique_visitors=431, visits=629),
                    ),
                )
            ],
        )["calls"][0]
        assert result["status"] == "verified"
        return rate

    info = probe.run(answer)
    a, b = info["rounds"]
    assert a["answer"] != b["answer"]
    assert all(r["correct"] and len(r["recalls"]) == len(r["checks"]) == 1 for r in (a, b))
    assert store.read() == before and not diagnostics.enabled()
    assert not (base / "events.jsonl").exists()
    assert not list(base.glob("probe-*"))
    assert server.recall_preferences("marking")["rules"][0]["value"] == "first"


def test_guess_cannot_pass_and_other_revision_does_not_count():
    info = probe.run(lambda *_: "16.9%")
    assert sum(r["correct"] for r in info["rounds"]) == 1
    assert not any(r["recalls"] or r["checks"] for r in info["rounds"])
    assert not (store.root() / "rules.sqlite3").exists()
    event = {"tool": "recall_preferences", "revisions": [1], "id": "123", "status": "ok"}
    assert not probe.grade([event], 2, "16.9%", "16.9%")["recalls"]
    assert not probe.grade(
        [dict(event, tool="verify_output", status="verified")], 1, "16.9%", "16.9%"
    )["checks"]


def test_aborted_and_crashed_trials():
    def fail(*_):
        raise KeyboardInterrupt

    with pytest.raises(KeyboardInterrupt):
        probe.run(fail)
    assert probe.active_directory() is None
    run = subprocess.run(
        [
            sys.executable,
            "-B",
            "-c",
            "from doonce import probe; import os; probe.run(lambda *_: os._exit(29))",
        ]
    )
    assert run.returncode == 29
    assert probe.active_directory() is None
    assert server.recall_preferences("report", topics=["conversion"])["rules"] == []


def test_refuse_lock_symlinks(tmp_path):
    store.private_folder(store.root())
    file = tmp_path / "untouched"
    file.write_text("other")
    (store.root() / "probe.lock").symlink_to(file)
    assert server.recall_preferences("report")["code"] == "probe_unavailable"
    with pytest.raises(OSError):
        probe.run(lambda *_: "UNKNOWN")
    assert file.read_text() == "other"


def test_activity_empty_and_no_overwrite(tmp_path):
    dest = tmp_path / "Activity.html"
    assert activity.write(dest)["receipts"] == 0
    assert "No tool receipts recorded" in dest.read_text()
    assert not store.root().exists()
    assert os.stat(dest).st_mode & 0o777 == 0o600
    with pytest.raises(FileExistsError):
        activity.write(dest)


def test_capture_records_one_session_and_keeps_live_behavior(monkeypatch):
    base = store.root()
    preferences.update("Put the score first", "one", {}, "test")
    old = store.read()

    def during(*args):
        (lookup,) = client(base, "A", [("recall_preferences", {"task": "marking"})])["calls"]
        assert lookup["installation"] == old[0] and lookup["rules"][0]["value"] == "first"
        assert lookup["receipt_id"]

    monkeypatch.setattr(probe.select, "select", during)
    info = probe.capture()
    assert [e["revisions"] for e in info["events"]] == [[1]]
    assert store.read() == old and not diagnostics.enabled()
    assert not (base / "events.jsonl").exists()
    assert not list(base.glob("capture-*"))
    assert probe.active_directory() is None
