import json
import subprocess
import sys

from doonce import server, store


def test_minimise_and_forget():
    r = server.update_preference("I prefer short reports", "private-id", {})
    assert r["status"] == "created"
    assert (
        server.update_preference("I prefer short reports", "private-id", {})["status"] == "replayed"
    )
    assert server.inspect_preferences("report.length")["rules"][0]["origin"] == "update"
    with store.connection() as db:
        data = "\n".join(db.iterdump())
        assert "I prefer" not in data and "private-id" not in data
        assert db.execute("select count(*) from feedback").fetchone()[0] == 1
    assert server.manage_preference("forget", "report.length", 1, "x", False)["status"] == "error"
    assert (
        server.manage_preference("forget", "report.length", 1, "y", True)["status"] == "forgotten"
    )
    with store.connection() as db:
        assert "report.length" not in "\n".join(db.iterdump())
    assert (
        server.update_preference("I prefer short reports", "private-id", {})["code"] == "spent_id"
    )


def test_cli(tmp_path):
    def run(*args):
        return json.loads(subprocess.check_output([sys.executable, "-m", "doonce.cli", *args]))

    assert run("set", "Put the score first")["status"] == "created"
    assert run("list") == [run("explain", "mark.order")]
    assert run("pause", "mark.order", "1")["status"] == "pause"
    assert run("recall", "marking") == []
    assert run("undo", "mark.order", "2")["rules"][0]["paused"] == 0
    assert run("export", tmp_path / "save.json")["count"] == 1
    assert json.loads((tmp_path / "save.json").read_text())["preferences"] == run("list")
    assert run("forget", "mark.order", "3")["status"] == "forgotten"
