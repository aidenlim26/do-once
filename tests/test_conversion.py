import pytest
from pydantic import ValidationError

from doonce import server

COUNTS = dict(signups=73, unique_visitors=431, visits=629)


def check(candidate, **changes):
    return server.verify_output(
        "conversion", server.Draft(candidate=candidate, **(COUNTS | changes))
    )


def test_supplied_reversal():
    assert check("16.9%")["status"] == "unable_to_verify"
    assert (
        server.update_preference("Use unique visitors as the denominator for conversion.", "x")[
            "status"
        ]
        == "created"
    )
    assert check("16.9%")["status"] == "verified"
    assert check("16.90%")["code"] == "wrong_precision"
    assert check("11.6%")["status"] == "failed"
    assert check("11.6%", denominator="visits")["rule_revisions"] == {}
    assert check("16.9%")["rule_revisions"] == {"report.definition": 1}
    assert (
        server.update_preference(
            "Change: use total visits for conversion.", "y", {"report.definition": 1}
        )["status"]
        == "superseded"
    )
    assert check("16.9%")["status"] == "failed"
    assert check("11.6%")["rule_revisions"] == {"report.definition": 2}
    assert check("11.6%")["basis"] == "supplied_values"
    assert check("11.6%")["status"] == "verified"
    assert check("12%", decimals=0)["status"] == "verified"
    assert check("12.5%", signups=1, visits=8)["status"] == "verified"
    assert check("6.3%", signups=1, visits=16)["status"] == "verified"


@pytest.mark.parametrize(
    "candidate,changes",
    [
        ("0%", {"visits": 0}),
        ("UNKNOWN", {}),
        ("11.6% or 16.9%", {}),
        ("11.6%", {"signups": None}),
        ("11.6%", {"visits": None}),
        ("11.6", {}),
    ],
)
def test_incomplete_conversion(candidate, changes):
    assert check(candidate, denominator="visits", **changes)["status"] == "unable_to_verify"


@pytest.mark.parametrize("bad", [-1, 1.1, True, 10**12, "11"])
def test_invalid_counts(bad):
    with pytest.raises(ValidationError):
        check("11.6%", visits=bad)
