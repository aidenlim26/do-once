"""Closed vocabulary. Only the predefined values and summaries can reach storage or recall."""

import re

from . import store

# Family, optional context, deterministic checker, value -> user-facing default.
CATALOG = {
    "mark.order": (
        "marking",
        "",
        "marks",
        {"first": "Show the total first.", "last": "Show the total last."},
    ),
    "mark.format": (
        "marking",
        "",
        "",
        {
            "fraction": "Give scores as fractions only.",
            "percent": "Give scores as percentages only.",
        },
    ),
    "mark.breakdown": (
        "marking",
        "",
        "",
        {"each": "Show marks per question.", "total": "Show only the overall mark."},
    ),
    "mark.check": (
        "marking",
        "claimed_total",
        "marks",
        {
            "steps": "Check the total and show the addition.",
            "result": "Check the total and give only the corrected result.",
        },
    ),
    "math.example": (
        "maths",
        "explanation",
        "",
        {
            "worked": "Include a worked numerical example.",
            "rule": "Give the rule without an example.",
        },
    ),
    "math.form": (
        "maths",
        "square_root",
        "",
        {
            "exact": "Give exact square roots.",
            "decimal": "Round square roots to two decimal places.",
        },
    ),
    "math.method": (
        "maths",
        "algebra",
        "",
        {
            "steps": "Show the rearrangement before the answer.",
            "final": "Give only the final answer.",
        },
    ),
    "email.signoff": (
        "email",
        "professional",
        "",
        {"kind": "End with Kind regards.", "best": "End with Best wishes."},
    ),
    "email.subject": (
        "email",
        "professional",
        "",
        {"yes": "Start with a subject line.", "no": "Omit the subject line."},
    ),
    "email.spelling": (
        "email",
        "",
        "",
        {"uk": "Use British spelling.", "us": "Use American spelling."},
    ),
    "email.paragraphs": (
        "email",
        "professional",
        "",
        {"short": "Use short paragraphs.", "long": "Use detailed paragraphs."},
    ),
    "email.tone": (
        "email",
        "professional",
        "",
        {"friendly": "Use a friendly tone.", "formal": "Use a formal tone."},
    ),
    "notes.format": (
        "meeting",
        "",
        "",
        {"bullets": "Use bullet points.", "prose": "Use prose paragraphs."},
    ),
    "notes.order": (
        "meeting",
        "",
        "",
        {"actions": "Start with action items.", "decisions": "Put decisions before actions."},
    ),
    "report.heading": (
        "report",
        "",
        "",
        {
            "findings": "Use Findings as the first heading.",
            "results": "Use Results as the first heading.",
        },
    ),
    "report.precision": (
        "report",
        "percentages",
        "conversion",
        {
            "1": "Show percentages to one decimal place.",
            "2": "Show percentages to two decimal places.",
        },
    ),
    "report.definition": (
        "report",
        "conversion",
        "conversion",
        {
            "unique_visitors": "Divide sign-ups by unique visitors.",
            "visits": "Divide sign-ups by total visits.",
        },
    ),
    "report.currency": (
        "report",
        "hkd",
        "",
        {"hkd": "Write Hong Kong amounts with HKD.", "symbol": "Write Hong Kong amounts with HK$."},
    ),
    "report.length": (
        "report",
        "",
        "",
        {"short": "Keep reports concise.", "long": "Give detailed reports."},
    ),
    "file.date": (
        "naming",
        "",
        "names",
        {
            "iso": "Start filenames with YYYY-MM-DD.",
            "written": "Start filenames with day, abbreviated month and year.",
        },
    ),
    "file.separator": (
        "naming",
        "",
        "names",
        {
            "underscore": "Separate words with underscores.",
            "hyphen": "Separate words with hyphens.",
        },
    ),
    "pack.working": (
        "delivery",
        "",
        "pack",
        {
            "exclude": "Exclude working spreadsheets.",
            "include": "Include working spreadsheets only in proposals, subject to the approved manifest.",
        },
    ),
    "pack.folder": (
        "delivery",
        "",
        "",
        {"type": "Group proposed files by type.", "flat": "Propose a flat folder."},
    ),
}
FAMILIES = sorted({c[0] for c in CATALOG.values()})
SCORE = r"(?:total(?: score| mark)?|grade|mark|score)"
MARK = r"(?:when(?:ever)? (?:you )?(?:mark(?:ing)?|grad(?:e|ing))(?: my work)?|for (?:marking|assessments)|of marked work)"
PLACEMENT = re.compile(
    rf"(?:{MARK},? )?(?:(stop|never|don't|do not) )?(?:(?:put|putting|place|placing|give|show|showing|list|write|move|display|start with|lead with|finish with|end with) )?(?:me )?(?:my |the )?{SCORE} (?:to |at )?(?:the )?(first|last|end|start|top|bottom|beginning|up front|before feedback|after feedback)(?: {MARK})?(?: instead)?"
)
# Full clauses only. Wildcard captures never become instructions.
PAIR = {
    "mark.format": (
        r"(?:when returning assessment scores, )?use fractions only(?: for (?:marks|scores))?",
        r"show (?:assessment results|marks|scores) as percentages only",
    ),
    "mark.breakdown": (
        r"(?:when marking, )?show every question separately",
        r"(?:for marking results, )?give only the overall mark",
    ),
    "mark.check": (
        r"when i give you a claimed mark total, check it and show the addition",
        r"for checks of claimed marks, give the corrected total without the arithmetic",
    ),
    "math.example": (
        r"include a worked (?:numerical )?example when explaining maths?",
        r"for maths? explanations, give the general rule without an example",
    ),
    "math.form": (
        r"give exact answers to square root problems",
        r"for square roots, give only a decimal to two places",
    ),
    "math.method": (
        r"for algebra, show the rearrangement before the answer",
        r"give only the final answer to algebra questions",
    ),
    "email.signoff": (
        r"end professional emails with kind regards",
        r"use best wishes at the end of professional emails",
    ),
    "email.subject": (
        r"start professional email drafts with a subject line",
        r"omit subject lines from professional email drafts",
    ),
    "email.tone": (
        r"(?:use )?(?:a )?friendl(?:y|ier) tone (?:in|for) (?:my )?(?:professional )?emails",
        r"(?:use )?(?:a )?formal tone (?:in|for) (?:my )?(?:professional )?emails",
    ),
    "notes.format": (
        r"use bullet(?: point)?s for meeting (?:notes|summaries)",
        r"use (?:prose|(?:prose )?paragraphs) for meeting (?:notes|summaries)",
    ),
    "notes.order": (
        r"start meeting summaries with action items",
        r"put decisions before actions in meeting summaries",
    ),
    "report.heading": (
        r"start (?:short )?reports with a heading called findings",
        r"use results as the first report heading",
    ),
    "report.currency": (
        r"(?:show hong kong currency amounts using|use) hkd (?:for hong kong amounts )?in reports",
        r"use hk\$ for hong kong amounts in reports",
    ),
    "report.length": (
        r"(?:shorter|short|concise|brief) reports|keep (?:my )?reports (?:short|concise)",
        r"(?:longer|long|detailed) reports",
    ),
    "file.date": (
        r"(?:put |use )?iso(?: 8601)? dates (?:at the start of|in|for) file ?names",
        r"use (?:day, abbreviated month and year|written dates) (?:at the start of|in|for) file ?names",
    ),
    "file.separator": (
        r"use underscores between words in file ?names",
        r"use hyphens between words in file ?names",
    ),
    "pack.working": (
        r"(?:exclude (?:working|internal) spreadsheets from (?:proposed client delivery lists|delivery zips)|keep (?:internal|working) spreadsheets out of delivery zips)",
        r"include working spreadsheets in proposed client delivery lists",
    ),
    "pack.folder": (
        r"group proposed client delivery files into folders by file type",
        r"use one flat folder for all proposed client delivery files",
    ),
}
PREAMBLE = re.compile(
    r"^(?:my preference is the following|for future work, please follow this preference|here is how i want you to handle this going forward|i want you to keep doing the following)\.\s+"
)
LOCAL = re.compile(
    r"\b(?:this (?:once|time|task|one|email|file|report|answer|draft|output|project|paper|instance)|just now|only today|for now|one[- ]off|temporarily|on this|today only)\b"
)


def clause(text, known):
    text = re.sub(
        r"^(?:(?:please|always|from now on,?|going forward,?|i prefer|i want you to|i'd like you to|remember to|my preference is) )+",
        "",
        text,
    )
    text = re.sub(r"(?: from now on| going forward| by default)$", "", text)
    text = text.removesuffix(" please")
    # Canonicalise supported syntactic variants before applying the closed grammar.
    text = re.sub(
        r"^(?:i want |please )?(?:the |my )?(score|grade|total) (?:shown|listed|displayed) (before|after) (?:my )?(?:comments|feedback)$",
        r"put the \1 \2 feedback",
        text,
    )
    text = re.sub(
        r"^end (?:my )?(?:work|professional) emails with best wishes$",
        "use best wishes at the end of professional emails",
        text,
    )
    text = re.sub(
        r"^separate (?:words in )?file ?names (?:with|using) (hyphens|underscores)$",
        r"use \1 between words in filenames",
        text,
    )
    text = re.sub(
        r"^(?:write|give) (?:my )?meeting notes (?:as|in) (prose|paragraphs|bullets|bullet points)$",
        r"use \1 for meeting notes",
        text,
    )
    text = re.sub(
        r"^(?:don't|do not|never) include (?:working |internal )?spreadsheets in (?:client )?(?:delivery files|delivery zips|deliveries)$",
        "exclude working spreadsheets from delivery zips",
        text,
    )
    text = re.sub(
        r"^give (?:square )?roots in exact form$",
        "give exact answers to square root problems",
        text,
    )
    m = PLACEMENT.fullmatch(text)
    if m:
        first = m[2] in {"first", "start", "top", "beginning", "up front", "before feedback"}
        return {"mark.order": "first" if first != bool(m[1]) else "last"}
    m = re.fullmatch(
        r"(start|lead|end|finish) (?:my |each |the )?(?:feedback|marking|assessment|marked work) with (?:the )?"
        + SCORE,
        text,
    )
    if m:
        return {"mark.order": "first" if m[1] in ("start", "lead") else "last"}
    m = re.fullmatch(
        r"(?:use )?(?:(british|uk|american|us) (?:english|spelling)(?: and (?:use )?)?)?(?:(short|detailed) paragraphs)? (?:in|for) (?:my )?(professional )?emails",
        text,
    )
    if m:
        found = {}
        if m[1]:
            found["email.spelling"] = "uk" if m[1] in ("uk", "british") else "us"
            if m[3]:
                found["email.spelling.professional"] = found.pop("email.spelling")
        if m[2]:
            found["email.paragraphs"] = "short" if m[2] == "short" else "long"
        return found
    m = re.fullmatch(
        r"(?:(?:when calculating (?:campaign )?conversion[,]? use|(?:calculate|define) (?:campaign )?conversion (?:from|as)|use) sign-?ups (?:divided by|over|/) (unique visitors|total visits|visits)(?: for (?:campaign )?conversion)?|(?:use|change (?:the )?(?:conversion )?denominator to|switch to) (unique visitors|total visits|visits)(?: as the denominator for (?:campaign )?conversion| for (?:campaign )?conversion)?)(?: instead)?",
        text,
    )
    if m and ("conversion" in text or "denominator" in text or "sign" in text):
        return {"report.definition": "unique_visitors" if "unique visitors" in text else "visits"}
    m = re.fullmatch(
        r"(?:use|show|round to) (one|two|1|2) decimal places?( for (?:percentages in reports|report percentages|conversion))?",
        text,
    )
    if m and (m[2] or "report.definition" in known):
        return {"report.precision": "1" if m[1] in ("one", "1") else "2"}
    for key, pair in PAIR.items():
        for value, pattern in zip(CATALOG[key][3], pair, strict=True):
            if re.fullmatch(pattern, text):
                return {key: value}
    return {}


CATALOG["email.spelling.professional"] = ("email", "professional", "", CATALOG["email.spelling"][3])


def parse(statement):
    if not 1 <= len(statement) <= 600 or any(ch in statement for ch in '"“”‘' + chr(96) + "<>\n\r"):
        return {}
    text = PREAMBLE.sub("", " ".join(statement.casefold().replace("’", "'").split())).strip(".!")
    if LOCAL.search(text):
        return {}
    # Keep the entire remaining clause subject to the same closed grammar.
    text = re.sub(r"^(?:(?:change|correction)\s*:\s*|actually,? )", "", text, count=1)
    text = re.sub(r"\bwhen kmarking\b", "when marking", text)
    text = re.sub(r"\bup top\b", "at the top", text)
    single = clause(text, {})
    if single:
        return single
    changes = {}
    for part in re.split(
        r"[.!;]+\s*|,? (?:and |then )(?=(?:put|use|keep|show|exclude|include|calculate|give|start|end|stop) )",
        text,
    ):
        result = clause(part.strip(), changes)
        if not result or any(k in changes and changes[k] != v for k, v in result.items()):
            return {}
        changes.update(result)
    return changes


def summary(row, detail=False):
    key = row["key"]
    family, topic, check, values = CATALOG[key]
    info = dict(
        key=key,
        value=row["value"],
        rule=values[row["value"]],
        revision=row["revision"],
        reason=family + (" / " + topic if topic else ""),
        check=check or "unavailable",
    )
    if detail:
        info.update(
            paused=bool(row["paused"]),
            origin=row["event"],
            source=row["source"],
            updated_utc=row["created"],
        )
    return info


ALIASES = {
    "mark": "marking",
    "grading": "marking",
    "assessment": "marking",
    "math": "maths",
    "meeting_notes": "meeting",
    "professional_email": "email",
    "campaign_conversion": "report",
    "filename": "naming",
    "pack": "delivery",
    "zip": "delivery",
}


def recall(task, current, output="", topics=(), override=()):
    labels = {task, output, *topics}
    family = ALIASES.get(task, task)
    if family not in FAMILIES and task in ("", "auto"):
        family = {"pptx": "report", "zip": "delivery", "filename": "naming", "email": "email"}.get(
            output
        )
    if "campaign_conversion" in labels:
        labels.add("conversion")
    if "conversion" in labels:
        labels.add("percentages")
    if "professional_email" in labels:
        labels.add("professional")
    result = []
    for k, row in current.items():
        if row["paused"] or k in override:
            continue
        group, topic, _, _ = CATALOG[k]
        if family == group and (not topic or topic in labels):
            result.append(summary(row))
    spellings = [r for r in result if r["key"].startswith("email.spelling")]
    if len(spellings) > 1:
        result.remove(min(spellings, key=lambda r: r["revision"]))
    return sorted(result, key=lambda r: (not CATALOG[r["key"]][1], r["key"]))


def update(statement, request_id, expected, source):
    from .learning import features

    changes = parse(statement)
    if not changes or set(expected) - changes.keys():
        return {
            "status": "rejected",
            "code": "no_clear_default",
            "hint": "Keep this request local. Use only direct supported preferences.",
        }
    receipt = store.mutate(changes, expected, request_id, source, features=features(statement))
    if "rules" in receipt:
        receipt["rules"] = [summary(row, True) for row in receipt["rules"]]
    return receipt
