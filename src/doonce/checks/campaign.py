"""One explicit formula, one unique CSV row and one selectable slide claim."""

import csv
import re
from decimal import ROUND_HALF_UP, Decimal
from io import StringIO
from pathlib import PurePosixPath
from time import monotonic

from defusedxml import ElementTree as xml

from .archive import entries
from .names import MONTHS
from .result import FAIL, OK, checksum, missing, result

HEADERS = ["client", "period", "signups", "unique_visitors", "visits"]
DENOMINATORS = ("unique_visitors", "visits")
P = "{http://schemas.openxmlformats.org/presentationml/2006/main}"
A = "{http://schemas.openxmlformats.org/drawingml/2006/main}"
R = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}"
REL = "{http://schemas.openxmlformats.org/package/2006/relationships}"


def metric(data, client, period, denominator, decimals=1, units="percent"):
    if (
        denominator not in DENOMINATORS
        or type(decimals) is not int
        or not 0 <= decimals <= 4
        or units != "percent"
    ):
        raise ValueError("unsupported_binding")
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9 &.-]{0,63}", client) or not re.fullmatch(
        r"[1-9][0-9]{3}-(0[1-9]|1[012])", period
    ):
        raise ValueError("invalid_client_or_period")
    if len(data) > 1_000_000 or b"\x00" in data:
        raise ValueError("csv_limit")
    try:
        reader = csv.reader(StringIO(data.decode("utf-8-sig")), strict=True)
        if next(reader, None) != HEADERS:
            raise ValueError("csv_headers")
        matches = []
        for row in reader:
            if len(row) != 5 or reader.line_num > 10001:
                raise ValueError("csv_shape")
            if (row[0].strip().casefold(), row[1].strip()) == (client.casefold(), period):
                matches.append((reader.line_num, row))
    except (UnicodeError, csv.Error) as exc:
        raise ValueError("invalid_csv") from exc
    if len(matches) != 1:
        raise ValueError("ambiguous_row" if matches else "no_matching_row")
    line, row = matches[0]
    if not all(re.fullmatch(r"[0-9]{1,12}", x) for x in row[2:]):
        raise ValueError("invalid_count")
    numerator = int(row[2])
    index = HEADERS.index(denominator)
    count = int(row[index])
    display = rate_display(numerator, count, decimals)
    return {
        "client": client,
        "period": period,
        "row": line,
        "numerator": numerator,
        "numerator_cell": f"C{line}",
        "denominator": denominator,
        "denominator_count": count,
        "denominator_cell": f"{'DE'[index - 3]}{line}",
        "unit": "percent",
        "scale": 100,
        "rounding": "ROUND_HALF_UP",
        "decimals": decimals,
        "display": display,
    }


def rate_display(signups, count, decimals):
    if not count:
        raise ValueError("zero_denominator")
    rate = (Decimal(signups) * 100 / count).quantize(
        Decimal(1).scaleb(-decimals), rounding=ROUND_HALF_UP
    )
    return f"{rate}%"


def supplied(candidate, signups, unique_visitors, visits, denominator, decimals):
    scope = "One supplied percentage only. Source row, transcription and final reply unchecked."
    basis = "supplied_values"
    location = "Supplied conversion rate"
    if denominator not in DENOMINATORS:
        return missing(
            "missing_definition",
            "Recall the definition or request an explicit denominator.",
            location,
            basis,
            scope,
        )
    count = unique_visitors if denominator == "unique_visitors" else visits
    if signups is None or count is None:
        return missing(
            "missing_counts", f"Supply signups and {denominator}.", location, basis, scope
        )
    if not count:
        return missing(
            "zero_denominator", "The conversion rate is undefined.", location, basis, scope
        )
    expected = rate_display(signups, count, decimals)
    if not re.fullmatch(r"[0-9]{1,14}(?:[.][0-9]{1,8})?%", candidate):
        return missing(
            "unsupported_claim_units",
            "Supply exactly one percentage.",
            location,
            basis,
            scope,
            expected=expected,
        )
    delta = Decimal(candidate[:-1]) - Decimal(expected[:-1])
    return result(
        OK if candidate == expected else FAIL,
        "conversion" if candidate == expected else ("wrong_rate" if delta else "wrong_precision"),
        basis,
        location,
        scope,
        expected,
        candidate,
        "" if candidate == expected else f"Use {expected} and recheck.",
        numerator=signups,
        denominator=denominator,
        denominator_count=count,
        decimals=decimals,
        rounding="ROUND_HALF_UP",
        percentage_points=f"{delta:+f}",
    )


def tree(data):
    if len(data) > 1_000_000:
        raise ValueError("xml_limit")
    root = xml.fromstring(data, forbid_dtd=True)
    if sum(1 for _ in root.iter()) > 20000:
        raise ValueError("xml_limit")
    return root


def slide_claim(data, heading):
    started = monotonic()
    members = entries(data)
    if any(n.lower().endswith((".pptx", ".bin", ".vba")) for n in members):
        raise ValueError("embedded_object")
    types = tree(members["[Content_Types].xml"])
    if not any(
        t.get("PartName") == "/ppt/presentation.xml"
        and t.get("ContentType", "").endswith("presentation.main+xml")
        for t in types
    ):
        raise ValueError("unsupported_presentation")
    pres = tree(members["ppt/presentation.xml"])
    rels = {}
    for link in tree(members["ppt/_rels/presentation.xml.rels"]).findall(REL + "Relationship"):
        if link.get("Type") == R[1:-1] + "/slide":
            rid = link.get("Id")
            target = link.get("Target", "")
            if (
                not rid
                or rid in rels
                or link.get("TargetMode", "Internal") != "Internal"
                or not re.fullmatch(r"(?:/ppt/)?slides/slide[0-9]+\.xml", target)
            ):
                raise ValueError("ambiguous_slide_reference")
            rels[rid] = target[1:] if target.startswith("/") else str(PurePosixPath("ppt") / target)
    order = pres.findall(P + "sldIdLst/" + P + "sldId")
    if not 1 <= len(order) <= 100:
        raise ValueError("slide_count")
    candidates = []
    for i, slide in enumerate(order, 1):
        if monotonic() - started > 4:
            raise ValueError("parse_time_limit")
        name = rels[slide.attrib[R + "id"]]
        root = tree(members[name])
        if root.tag != P + "sld":
            raise ValueError("invalid_slide")
        texts = []
        for shape in root.findall(P + "cSld/" + P + "spTree//" + P + "sp"):
            if any(n.get("hidden") in ("1", "true") for n in shape.iter(P + "cNvPr")):
                continue
            for paragraph in shape.findall(P + "txBody/" + A + "p"):
                texts.append(
                    " ".join("".join(t.text or "" for t in paragraph.iter(A + "t")).split())
                )
        if heading in texts:
            if texts.count(heading) != 1 or root.get("show") in ("0", "false"):
                raise ValueError("ambiguous_heading")
            candidates.append((i, name, texts))
    if len(candidates) != 1:
        raise ValueError("duplicate_heading" if candidates else "missing_selectable_heading")
    slide_no, name, texts = candidates[0]
    claims = [t for t in texts if re.match(r"(?i)^conversion rate\b", t)]
    if len(claims) != 1:
        raise ValueError("duplicate_label" if claims else "missing_selectable_claim")
    m = re.fullmatch(r"(?i)conversion rate\s*:?\s*([0-9]{1,14}(?:\.[0-9]{1,8})?%)", claims[0])
    if not m:
        raise ValueError("unsupported_claim_units")
    return slide_no, name, m[1]


def verify(data, deck, client, period, denominator, decimals=1, revision=None, units="percent"):
    scope = "Only the labelled conversion rate in selectable slide text. Other content and layout unchecked."
    basis = "inspected_files"
    proof = dict(
        source_sha256=checksum(data), deck_sha256=checksum(deck), rule_revisions=revision or {}
    )
    try:
        source = metric(data, client, period, denominator, decimals, units)
    except ValueError as exc:
        return missing(
            str(exc),
            "Check the unique source row, period, counts and formula.",
            "CSV",
            basis,
            scope,
            **proof,
        )
    heading = f"{client} | {MONTHS[int(period[-2:]) - 1]} {period[:4]}"
    expected = source["display"]
    proof.update(source=source, heading=heading, label="Conversion rate")
    try:
        slide, name, claim = slide_claim(deck, heading)
    except (KeyError, ValueError, xml.ParseError, TypeError, RecursionError) as exc:
        code = (
            str(exc)
            if isinstance(exc, ValueError) and re.fullmatch("[a-z_]{1,50}", str(exc))
            else "invalid_pptx"
        )
        return missing(
            code,
            "Use one selectable labelled rate under the exact client and month heading.",
            "PPTX",
            basis,
            scope,
            expected=expected,
            **proof,
        )
    delta = Decimal(claim[:-1]) - Decimal(expected[:-1])
    proof.update(slide=slide, part=name, percentage_points=f"{delta:+f}")
    location = f"Slide {slide}, Conversion rate / CSV row {source['row']}"
    return result(
        OK if claim == expected else FAIL,
        "conversion" if claim == expected else ("wrong_rate" if delta else "wrong_precision"),
        basis,
        location,
        scope,
        expected,
        claim,
        "" if claim == expected else f"Replace the displayed rate with {expected} and recheck.",
        **proof,
    )
