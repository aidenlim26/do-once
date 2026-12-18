import concurrent.futures

import pytest

from doonce import store


def write(value="first", token="1", rev=0):
    return store.mutate({"mark.order": value}, {"mark.order": rev}, token, "test")


def test_race():
    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        a = pool.submit(write)
        b = pool.submit(write, "last", "2")
        assert sorted([a.result()["status"], b.result()["status"]]) == ["conflict", "created"]
    assert len(store.read()[1]) == 1


def test_retry_and_deletion():
    write()
    assert write()["status"] == "replayed"
    assert write("last", "2", 1)["status"] == "superseded"
    assert write("first", "3", 1)["status"] == "conflict"
    assert write()["rules"][0]["value"] == "last"
    for action, rev, value, paused in [
        ("undo", 2, "first", 0),
        ("pause", 3, "first", 1),
        ("resume", 4, "first", 0),
    ]:
        r = store.mutate({"mark.order": None}, {"mark.order": rev}, action, "test", action)[
            "rules"
        ][0]
        assert (r["revision"], r["value"], r["paused"]) == (rev + 1, value, paused)
        assert bool(store.active()) != bool(paused)
    store.mutate({"mark.order": None}, {"mark.order": 5}, "forget", "test", "forget")
    assert not store.read()[1]
    with pytest.raises(store.Problem, match="retired"):
        write()
    assert write("last", "6")["rules"][0]["revision"] == 6
    assert write("first", "7", 1)["status"] == "conflict"
