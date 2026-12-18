from doonce import learning as ml
from doonce import preferences as p
from doonce import store


def test_feedback_and_forget():
    p.update("Put the score first", "a", {}, "test")
    p.update("Put the score first", "a", {}, "test")
    assert ml.fit("correction").n == {"marking": 1}
    for _ in range(2):
        ml.feedback("mark.order", 1, "relevant", "mark this answer for secretuser", "b")
        ml.feedback("mark.order", 1, "irrelevant", "a meeting", "c")
    assert ml.fit("task").n == {"marking": 1, "none": 1}
    with store.connection() as db:
        assert "secretuser" not in str(list(db.iterdump()))
    p.update("Put the score last", "d", {"mark.order": 1}, "test")
    assert store.active()["mark.order"]["value"] == "last"
    assert ml.fit("correction").n == {"marking": 2}
    store.mutate({"mark.order": None}, {"mark.order": 2}, "e", "test", "forget")
    assert not ml.fit("task").n and not ml.fit("correction").n
    assert ml.feedback("mark.order", 1, "relevant", "mark this", "b")["status"] == "conflict"
