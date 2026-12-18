import json

from doonce import diagnostics, server, store


def test_opt_in():
    path = store.root() / "events.jsonl"
    server.recall_preferences("marking")
    assert not path.exists()
    diagnostics.configure("on")
    server.update_preference("Put the score first", "private-token")
    server.recall_preferences("marking")
    diagnostics.configure("off")
    server.recall_preferences("marking")
    assert "score" not in path.read_text() and "private" not in path.read_text()
    rows = [json.loads(line) for line in path.read_text().splitlines()]
    assert [row["revisions"] for row in rows] == [[1], [1]]


def test_receipts_do_not_contain_chat_text(tmp_path):
    from doonce import activity

    diagnostics.configure("on")
    diagnostics.configure("on")
    saved = server.update_preference("Change: put total score first when kmarking", "secret-id")
    read = server.recall_preferences("marking")
    check = server.verify_output(
        "marks",
        server.Draft(
            candidate="1/2\nprivate detail", items=[dict(question="q", earned=1, possible=2)]
        ),
    )
    diagnostics.configure("off")
    data = diagnostics.snapshot()
    assert [row["revisions"] for row in data["events"]] == [[1], [1], [1]]
    assert [row["id"] for row in data["events"]] == [x["receipt_id"] for x in (saved, read, check)]
    assert check["status"] == "verified"
    assert all(x not in str(data) for x in ("secret-id", "private detail", "score", "1/2"))
    assert "receipt_id" not in server.recall_preferences("marking")
    page = activity.render(data, "Test")
    assert all(x in page for x in (read["receipt_id"], "matched", "verified", "r1"))


def test_snapshot_invalid_rows_and_unsafe_files(tmp_path):
    import pytest

    diagnostics.configure("on")
    server.recall_preferences("marking")
    log = store.root() / "events.jsonl"
    with log.open("a") as f:
        f.write('{"tool":"<script>"}\nbroken\n')
    info = diagnostics.snapshot()
    assert len(info["events"]) == 1 and info["skipped"] == 2
    log.chmod(0o644)
    with pytest.raises(store.Problem):
        diagnostics.snapshot()
    log.rename(tmp_path / "renamed")
    log.symlink_to(tmp_path / "renamed")
    with pytest.raises(OSError):
        diagnostics.snapshot()
