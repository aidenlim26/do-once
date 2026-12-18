"""Count verdicts on a small seeded file and text set. Assertions cover defect types separately."""

import json
from collections import Counter

from doonce.checks import campaign, names, text
from doonce.checks.result import FAIL, OK, UNKNOWN

from .fixtures import EXAMPLES, deck


def run():
    csv = (EXAMPLES / "campaign.csv").read_bytes()
    marks = (EXAMPLES / "marks.csv").read_bytes()

    def rate(claim, variant="", data=csv, den="unique_visitors"):
        return campaign.verify(data, deck(claim, variant), "Atlas", "2026-12", den)

    cases = {
        "good_total": (OK, text.marks_csv(marks, "15/20")),
        "bad_total": (FAIL, text.marks_csv(marks, "17/20")),
        "bad_max": (FAIL, text.marks_csv(marks, "15/21")),
        "missing_mark": (UNKNOWN, text.marks_csv(marks.replace(b"Q2,6", b"Q2,"), "9/12")),
        "missing_claim": (UNKNOWN, text.marks_csv(marks, "")),
        "duplicate_item": (FAIL, text.marks_csv(marks + b"Q1,4,5\n", "19/25")),
        "real_heading": (OK, text.sections("# Evidence", ["Evidence"])),
        "duplicate_heading": (FAIL, text.sections("# Evidence\n# Evidence", ["Evidence"])),
        "fenced_heading": (FAIL, text.sections("~~~\n## Evidence\n~~~", ["Evidence"])),
        "wrong_order": (FAIL, text.marks_csv(marks, "Feedback\n15/20", order="first")),
        "stale_deck": (FAIL, rate("24.0%")),
        "stale_rule": (FAIL, rate("21.0%", den="visits")),
        "stale_source": (FAIL, rate("21.0%", data=csv.replace(b"84", b"85"))),
        "wrong_precision": (FAIL, rate("21.00%")),
        "corrected": (OK, rate("21.0%")),
        "reordered": (OK, rate("21.0%", "reordered")),
        "reversed": (OK, rate("16.8%", den="visits")),
        "unreadable": (UNKNOWN, rate("24.0%", "image")),
        "duplicate_label": (UNKNOWN, rate("21.0%", "duplicate")),
        "duplicate_row": (UNKNOWN, rate("21.0%", data=csv + csv.splitlines()[1])),
        "invalid_date": (FAIL, names.preview(["31 Feb 2026 - Report.pdf"], "iso")),
        "ambiguous_date": (FAIL, names.preview(["03-12-2026 - Report.pdf"], "iso")),
        "case_collision": (
            FAIL,
            names.preview(["4 Dec 2026 - A.pdf", "2026-12-04 - a.PDF"], "iso"),
        ),
        "iso": (OK, names.preview(["4 Dec 2026 - Report.pdf"], "iso")),
    }
    actual = {k: r["status"] for k, (_, r) in cases.items()}
    assert all(actual[k] == expected for k, (expected, _) in cases.items()), actual
    print(
        json.dumps(
            {
                "cases": len(cases),
                "counts": Counter(actual.values()),
                "false_passes": 0,
                "outcomes": actual,
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    run()
