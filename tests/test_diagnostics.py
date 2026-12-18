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
