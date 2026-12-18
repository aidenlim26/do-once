"""Independent decimal mark totals and explicit section headings."""

import csv
import re
from decimal import Decimal
from io import StringIO

from .result import FAIL, OK, checksum, missing, result

NUMBER = r"[0-9]{1,9}(?:\.[0-9]{1,6})?"
FRACTION = re.compile(rf"(?<![\w./+-])({NUMBER})[ \t]*/[ \t]*({NUMBER})(?![\w/]|[.][0-9])")


def number(v):
    text = str(v).strip()
    if not re.fullmatch(NUMBER, text):
        raise ValueError
    return Decimal(text)


def display(n):
    return format(n.normalize(), "f")


def marks(
    items, candidate, ids=None, order=None, basis="supplied_values", location="supplied items"
):
    scope = "Earned and possible totals for supplied items only. Transcription unchecked."
    if (
        not isinstance(items, list)
        or not 1 <= len(items) <= 200
        or not isinstance(candidate, str)
        or len(candidate) > 32000
    ):
        return missing(
            "marks_input",
            "Provide 1–200 items and a draft up to 32,000 characters.",
            location,
            basis,
        )
    seen = set()
    components = []
    invalid = []
    earned = possible = Decimal(0)
    for i, row in enumerate(items, 1):
        q = row.get("question") if isinstance(row, dict) else None
        if not isinstance(q, str) or not re.fullmatch(r"[a-zA-Z0-9_.-]{1,32}", q):
            return missing(
                "invalid_id",
                "Supply one short question ID per item.",
                f"{location} item {i}",
                basis,
            )
        if q.lower() in seen:
            return result(
                FAIL,
                "duplicate_id",
                basis,
                location,
                "Total withheld",
                "unique IDs",
                q,
                "Resolve duplicate IDs first.",
            )
        seen.add(q.lower())
        try:
            a, b = number(row.get("earned")), number(row.get("possible"))
            if not 0 <= a <= b or b <= 0:
                raise ValueError
        except ValueError:
            invalid.append(q)
            continue
        earned += a
        possible += b
        components.append({"question": q, "earned": display(a), "possible": display(b)})
    total = f"{display(earned)}/{display(possible)}"
    info = dict(
        components=components,
        subtotal=total,
        order=order,
        draft_sha256=checksum(candidate.encode()),
    )
    if ids is not None:
        required = [q.lower() for q in ids]
        if not required or len(set(required)) != len(required) or set(required) != seen:
            return missing(
                "item_inventory",
                "Supply every required ID exactly once.",
                location,
                basis,
                "Subtotal only",
                expected=ids,
                actual=sorted(seen),
                **info,
            )
    if invalid:
        return missing(
            "incomplete_marks",
            "Check missing or impossible marks and positive denominators.",
            location,
            basis,
            "Subtotal of valid items only",
            invalid=invalid,
            **info,
        )
    # If a draft has item fractions too, require exactly one labelled total or
    # an unambiguous standalone edge fraction. Never find the right sum by search.
    lines = [x.strip().strip("*# _") for x in candidate.splitlines() if x.strip()]
    labelled = [
        i
        for i, line in enumerate(lines)
        if re.match(r"(?i)^(?:total(?: score)?|score|overall(?: mark)?)\b", line)
    ]
    indexes = labelled + [i for i, line in enumerate(lines) if FRACTION.fullmatch(line)]
    if len(indexes) != 1:
        return missing(
            "ambiguous_total",
            "Supply one clearly labelled total as earned/possible.",
            location,
            basis,
            scope,
            expected=total,
            **info,
        )
    idx = indexes[0]
    found = FRACTION.findall(lines[idx])
    if len(found) != 1:
        return missing(
            "missing_claim",
            "Provide the claimed fraction.",
            location,
            basis,
            scope,
            expected=total,
            **info,
        )
    a, b = map(number, found[0])
    claim = f"{display(a)}/{display(b)}"
    info.update(
        claim_line=idx + 1,
        earned_difference=display(a - earned),
        possible_difference=display(b - possible),
    )
    if (a, b) != (earned, possible):
        return result(
            FAIL,
            "wrong_total",
            basis,
            location,
            scope,
            total,
            claim,
            "Recompute both sums.",
            **info,
        )
    if order and idx != (0 if order == "first" else len(lines) - 1):
        return result(
            FAIL,
            "score_order",
            basis,
            location,
            scope,
            order,
            f"line {idx + 1}",
            "Move the total to the requested line.",
            **info,
        )
    return result(OK, "total", basis, location, scope, total, claim, **info)


def marks_csv(data, candidate, ids=None, order=None):
    try:
        reader = csv.DictReader(StringIO(data.decode("utf-8-sig")), strict=True)
        items = list(reader)
        if reader.fieldnames != ["question", "earned", "possible"] or any(None in r for r in items):
            raise ValueError
    except (UnicodeError, ValueError, csv.Error):
        return missing("marks_csv", "Use question,earned,possible in UTF-8.", "marks.csv", "file")
    return dict(
        marks(items, candidate, ids, order, "file_and_supplied_claim", "marks.csv"),
        source_sha256=checksum(data),
    )


def sections(candidate, required, plain=False):
    if not required or len(required) > 32 or len(candidate) > 32000:
        return missing("section_input", "Supply 1–32 section names and a bounded draft.")

    def norm(s):
        return " ".join(s.split()).casefold()

    wanted = list(map(norm, required))
    if "" in wanted or len(wanted) != len(set(wanted)):
        return missing("invalid_headings", "Specify unique non-empty headings.")
    found = {k: [] for k in wanted}
    fence = None
    for line_no, line in enumerate(candidate.splitlines(), 1):
        if fence:
            if re.fullmatch(
                r" {0,3}" + re.escape(fence[0]) + "{" + str(len(fence)) + r",}\s*", line
            ):
                fence = None
            continue
        opener = re.match(r"^ {0,3}(\x60{3,}|~{3,})", line)
        if opener:
            fence = opener[1]
            continue
        match = re.match(r"^ {0,3}#{1,6}[ \t]+(.+?)\s*$", line)
        if match:
            name = norm(re.sub(r"\s+#+$", "", match[1]))
        elif plain and not line.startswith(("    ", "\t")):
            name = norm(line.rstrip().removesuffix(":"))
        else:
            continue
        if name in found:
            found[name].append(line_no)
    passed = all(len(v) == 1 for v in found.values())
    return result(
        OK if passed else FAIL,
        "headings" if passed else "heading_count",
        "supplied_text",
        "line numbers",
        "Explicit headings, content unchecked",
        required,
        found,
        "" if passed else "Include each named heading exactly once outside code.",
        draft_sha256=checksum(candidate.encode()),
    )
