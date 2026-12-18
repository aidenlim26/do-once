"""Additional fixed regression prompts kept separate from parser development."""

import pytest

from doonce import pack, store
from doonce import preferences as p
from scripts.fixtures import build


@pytest.mark.parametrize(
    "phrase,key,value",
    [
        ("Please show the mark up front when grading.", "mark.order", "first"),
        ("Stop putting my total before feedback", "mark.order", "last"),
        ("Place the grade at the bottom instead", "mark.order", "last"),
        ("I prefer shorter reports going forward.", "report.length", "short"),
        (
            "From now on, use UK spelling for professional emails",
            "email.spelling.professional",
            "uk",
        ),
        ("Always separate words in filenames using hyphens", "file.separator", "hyphen"),
        ("Please use paragraphs for meeting summaries.", "notes.format", "prose"),
        ("Never include internal spreadsheets in client deliveries", "pack.working", "exclude"),
        (
            "Calculate campaign conversion as signups divided by visits",
            "report.definition",
            "visits",
        ),
        ("Use ISO dates for file names by default", "file.date", "iso"),
    ],
)
def test_additional(phrase, key, value):
    assert p.parse(phrase) == {key: value}


def test_compound_erasure():
    p.update(
        "Use British spelling and short paragraphs in my professional emails.", "compound", {}, "A"
    )
    key = "email.paragraphs"
    change = ({key: None}, {key: store.active()[key]["revision"]}, "erase", "A", "forget")
    assert store.mutate(*change)["status"] == "forgotten"
    assert store.mutate(*change)["status"] == "replayed"
    with store.connection() as db:
        assert not db.execute("SELECT * FROM feedback").fetchall()
    assert list(store.active()) == ["email.spelling.professional"]


def test_explicit_binding_for_one_export(tmp_path):
    p.update("Use total visits as the denominator for campaign conversion.", "a", {}, "A")
    folder = build(tmp_path / "override", "21.0%")
    selection = pack.stage(folder, False, "unique_visitors", 1)["selection"]
    r = pack.inspect(selection)
    assert r["status"] == "verified" and r["conversion"]["overrides"] == {
        "denominator": "unique_visitors",
        "decimals": 1,
    }
    assert r["conversion"]["rule_revisions"] == {}
    assert store.active()["report.definition"]["value"] == "visits"
