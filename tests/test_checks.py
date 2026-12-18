import io
import zipfile

import pytest
from lxml import etree as ET
from pypdf import PdfReader

from doonce.checks import campaign, names, text
from doonce.checks.result import FAIL, OK, UNKNOWN, repair
from scripts.fixtures import EXAMPLES, build, deck

DATA = (EXAMPLES / "campaign.csv").read_bytes()
MARKS = (EXAMPLES / "marks.csv").read_bytes()
UNIQUE = "unique_visitors"


def test_marks_and_coverage():
    assert text.marks_csv(MARKS, "**15/20**\nWell done!", order="first")["status"] == OK
    bad = text.marks_csv(MARKS, "17/20")
    assert (bad["expected"], bad["earned_difference"], bad["status"]) == ("15/20", "2", FAIL)
    assert len(bad["components"]) == 3
    missing = text.marks_csv(MARKS.replace(b"Q2,6", b"Q2,"), "9/12")
    assert (missing["status"], missing["subtotal"], missing["invalid"]) == (UNKNOWN, "9/12", ["Q2"])
    assert text.marks_csv(MARKS + b"Q1,4,5\n", "19/25")["code"] == "duplicate_id"
    assert text.marks_csv(MARKS, "15/20", ids=["Q1", "Q2", "Q3", "Q4"])["status"] == UNKNOWN
    assert text.marks_csv(MARKS, "Feedback\n15/20", order="first")["code"] == "score_order"
    assert text.marks_csv(MARKS, "Total 15/20\nTotal 12/20")["status"] == UNKNOWN
    assert text.marks_csv(MARKS, "")["status"] == UNKNOWN
    assert text.marks_csv(b"question,earned,possible\nQ1,2.25,4.5", "2.25/4.5")["status"] == OK
    for v in ["0", "NaN", "2", "-3", None, "1e6"]:
        assert text.marks([dict(question="A", earned=3, possible=v)], "3/3")["status"] == UNKNOWN
    assert [repair(dict(bad), i)["repair_requested"] for i in range(3)] == [True, True, False]


def test_markdown():
    wanted = ["Evidence", "Corrections"]
    tick = chr(96) * 3
    assert text.sections("## Evidence\ntext\n# Corrections ##", wanted)["status"] == OK
    for s in [
        "# Evidence\n# Evidence\n# Corrections",
        "    # Evidence\n## Corrections",
        tick + "md\n# Evidence\n" + tick + "\n# Corrections",
        "~~~\n## Evidence\n~~~\n# Corrections",
    ]:
        assert text.sections(s, wanted)["status"] == FAIL
    assert text.sections("Evidence:\ntext\nCorrections", wanted, True)["status"] == OK


@pytest.mark.parametrize(
    "client,period,expected",
    [
        ("Atlas", "2026-12", ["21.0%", "16.8%"]),
        ("Atlas", "2027-01", ["20.0%", "15.0%"]),
        ("Birch", "2026-12", ["40.0%", "25.0%"]),
    ],
)
def test_csv(client, period, expected):
    assert [
        campaign.metric(DATA, client, period, d)["display"] for d in (UNIQUE, "visits")
    ] == expected


def test_ambiguity_and_units():
    for data, c, p, d, u in [
        (DATA, "Cedar", "2026-12", UNIQUE, "percent"),
        (DATA, "Atlas", "2026-12", UNIQUE, "ratio"),
        (DATA, "Atlas", "2026-13", UNIQUE, "percent"),
        (DATA, "Atlas", "2026-12", "sales", "percent"),
        (DATA + DATA.splitlines()[1], "Atlas", "2026-12", UNIQUE, "percent"),
        (DATA.replace(b"84", b"=84"), "Atlas", "2026-12", UNIQUE, "percent"),
    ]:
        assert campaign.verify(data, deck(), c, p, d, units=u)["status"] == UNKNOWN
    assert (
        campaign.metric(DATA.replace(b"84,400", b"1,16"), "Atlas", "2026-12", UNIQUE)["display"]
        == "6.3%"
    )


def test_files(tmp_path):
    path = build(tmp_path / "Synthetic delivery", "21.0%")
    data = next(path.rglob("*.pptx")).read_bytes()
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        assert len([s for s in z.namelist() if s.startswith("ppt/slides/slide")]) == 7
        node = ET.fromstring(z.read("ppt/slides/slide7.xml"))
        assert "Conversion rate 21.0%" in node.xpath("//*[local-name()='t']/text()")
    pdf = PdfReader(path / "Supporting/Appendix.pdf")
    assert len(pdf.pages) == 1 and "400" in pdf.pages[0].extract_text()

    def verify(raw, source=DATA, den=UNIQUE):
        return campaign.verify(source, raw, "Atlas", "2026-12", den)

    stale = verify(deck())
    assert (stale["status"], stale["slide"], stale["percentage_points"]) == (FAIL, 7, "+3.0")
    assert (stale["source"]["numerator_cell"], stale["source"]["denominator_cell"]) == ("C2", "D2")
    assert verify(data)["status"] == OK
    assert verify(data, DATA, "visits")["expected"] == "16.8%"
    assert verify(data, DATA.replace(b"84", b"90"))["status"] == FAIL
    assert verify(deck("21.00%"))["code"] == "wrong_precision"
    assert verify(deck("21.0%", "reordered"))["slide"] == 1
    assert verify(deck("21.0%", "duplicate"))["code"] == "duplicate_label"
    assert verify(deck(variant="image"))["code"] == "missing_selectable_claim"
    assert verify(b"no slides")["status"] == UNKNOWN


def test_names():
    a = "4 Dec 2026 - Report.pdf"
    b = "2026-12-04 - Report.pdf"
    assert names.preview([a], "iso")["actual"][0]["after"] == b
    assert names.preview([b], "written")["actual"][0]["after"] == a
    for bad in [
        [a, b],
        [a, b.upper()],
        ["31 Feb 2026 - Report.pdf"],
        ["2-3-2026 - Report.pdf"],
        ["../" + a],
        ["/" + a],
        ["4 Dec 2026 - Café.pdf", "4 Dec 2026 - Cafe\u0301.pdf"],
    ]:
        assert names.preview(bad, "iso")["status"] == FAIL
    assert names.preview(["Report.pdf"])["status"] == UNKNOWN


def test_ambiguous_unlabelled_total():
    assert text.marks_csv(MARKS, "17/20\nTotal 15/20")["status"] == UNKNOWN


def test_invalid_xml_and_resource_limits(monkeypatch):
    import doonce.checks.campaign as reader

    with pytest.raises(ValueError):
        reader.tree(b"<!DOCTYPE root><root/>")
    with pytest.raises(ValueError):
        reader.tree(b"<r>" + b"<a/>" * 20001 + b"</r>")
    with pytest.raises(ValueError):
        reader.tree(b"<r>" + b" " * 1000000 + b"</r>")
    clock = iter([0, 6])
    monkeypatch.setattr(reader, "monotonic", lambda: next(clock))
    assert reader.verify(DATA, deck(), "Atlas", "2026-12", UNIQUE)["code"] == "parse_time_limit"
