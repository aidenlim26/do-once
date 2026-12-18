"""Preview only. No file APIs in this module."""

import re
import unicodedata
from datetime import date

from .result import FAIL, OK, missing, result

MONTHS = (
    "January February March April May June July August September October November December".split()
)


def canonical(name):
    return unicodedata.normalize("NFKC", name).casefold()


def safe_part(part):
    for value in (part, canonical(part)):
        if (
            not value
            or value in {".", ".."}
            or value.startswith(".")
            or value.strip(" .") != value
            or len(value.encode()) > 240
            or any(c in '/\\:*?"<>|' or unicodedata.category(c).startswith("C") for c in value)
        ):
            return False
    return True


def safe_relative(name):
    parts = name.split("/")
    return 1 <= len(parts) <= 5 and all(safe_part(p) for p in parts)


def parse_date(raw):
    if re.fullmatch(r"\d{4}-\d{2}-\d{2}", raw):
        return date.fromisoformat(raw)
    m = re.fullmatch(r"([0-9]{1,2}) ([a-zA-Z]+) ([0-9]{4})", raw)
    if not m:
        raise ValueError
    month = next((i for i, n in enumerate(MONTHS, 1) if m[2].title() in (n, n[:3])), None)
    if not month:
        raise ValueError
    return date(int(m[3]), month, int(m[1]))


def preview(names, style=None, separator=None):
    if (
        style not in (None, "iso", "written")
        or separator not in (None, "underscore", "hyphen")
        or not (style or separator)
        or not 1 <= len(names) <= 100
    ):
        return missing(
            "naming_rule",
            "Supply selected basenames and an ISO, written date or separator convention.",
        )
    proposed = []
    seen = set()
    for name in names:
        try:
            if not safe_part(name):
                raise ValueError
            stem, dot, ext = name.rpartition(".")
            if not stem or not dot or not ext:
                raise ValueError
            head, sep, rest = stem.partition(" - ")
            prefix = ""
            if style:
                if not sep or not rest:
                    raise ValueError
                dt = parse_date(head)
                prefix = (
                    dt.isoformat()
                    if style == "iso"
                    else f"{dt.day} {MONTHS[dt.month - 1][:3]} {dt.year:04d}"
                ) + sep
                stem = rest
            if separator:
                stem = re.sub(r"[ _-]+", "_" if separator == "underscore" else "-", stem)
            new = prefix + stem + dot + ext
            if not safe_part(new):
                raise ValueError
            if canonical(new) in seen:
                return result(
                    FAIL,
                    "collision",
                    "supplied_names",
                    "selection",
                    "No writes",
                    "distinct targets",
                    new,
                    "Resolve colliding names.",
                )
            seen.add(canonical(new))
            proposed.append({"before": name, "after": new})
        except (ValueError, UnicodeError):
            return result(
                FAIL,
                "unsafe_or_ambiguous",
                "supplied_names",
                "selection",
                "No writes",
                "safe basename and unambiguous date",
                name,
                "Use a real date and a basename with extension.",
            )
    return result(
        OK,
        "preview",
        "supplied_names",
        "selection",
        "Names only. No file read or modified.",
        style,
        proposed,
    )
