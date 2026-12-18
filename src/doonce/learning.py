"""Offline experiment. Nothing here writes a preference or authorises an action."""

import json
import math
import re
from collections import Counter, defaultdict

from . import store

# Binary features from a fixed public vocabulary. Do not record unknown tokens.
VOCAB = (
    "put show use stop no never prefer always when whenever every from future first last end beginning "
    "total mark score grade feedback reports report meeting minutes emails email filenames dates files "
    "delivery slides zip maths explain algebra conversion percentages visitors once this now today quoted "
    "example check reverse include exclude write please give short work paper results marking assessing "
    "assessment notes professional spelling signups draft explain math solve exact roots square answer "
    "summary filenames filename naming file package client campaign prepare name table graph message"
).split()
VOCAB = list(dict.fromkeys(VOCAB))


def features(text):
    words = set(re.findall(r"[a-z]+", text.lower()))
    return [i for i, w in enumerate(VOCAB) if w in words]


class Classifier:
    """Multinomial naive Bayes with add-one smoothing. Ranking only."""

    def __init__(self):
        self.n = Counter()
        self.count = defaultdict(Counter)

    def add(self, label, vector):
        self.n[label] += 1
        self.count[label].update(vector)

    def predict(self, text):
        vec = features(text)
        if not self.n or not vec:
            return "none"

        def score(label):
            counts = self.count[label]
            size = counts.total() + len(VOCAB)
            return math.log(self.n[label] + 1) + sum(math.log((counts[i] + 1) / size) for i in vec)

        return max(sorted(self.n), key=score)

    def size(self):
        return len(json.dumps([self.n, dict(self.count)], separators=(",", ":")).encode())


def feedback(key, revision, decision, phrase, request_id):
    """Local opt-in examples. A replay cannot count twice or restore deleted data."""
    if (
        decision not in ("relevant", "irrelevant", "correction", "rejected")
        or not 1 <= len(phrase) <= 600
    ):
        raise store.Problem("feedback_input", "Use one supported label and a short example.")
    token = store.digest(request_id)
    vector = features(phrase)
    with store.connection(True) as db:
        row = store.rows(db).get(key)
        if not row or row["revision"] != revision:
            return {"status": "conflict"}
        old = db.execute("SELECT 1 FROM requests WHERE id=?", (token,)).fetchone()
        if old:
            return {"status": "replayed"}
        db.execute("INSERT INTO requests VALUES(?,NULL)", (token,))
        db.execute("INSERT INTO affected VALUES(?,?)", (token, key))
        db.execute(
            "INSERT INTO feedback VALUES(?,?,?,?)", (token, key, decision, json.dumps(vector))
        )
    return {"status": "recorded"}


def fit(purpose):
    from .preferences import CATALOG

    model = Classifier()
    labels = (
        {"relevant", "irrelevant"}
        if purpose == "task"
        else {"created", "superseded", "unchanged", "correction", "rejected"}
    )
    with store.connection() as db:
        for row in db.execute("SELECT key,label,features FROM feedback"):
            if row["label"] in labels:
                target = (
                    "none" if row["label"] in ("rejected", "irrelevant") else CATALOG[row["key"]][0]
                )
                model.add(target, json.loads(row["features"]))
    return model


def match_baseline(text):
    for family, pattern in {
        "marking": r"marks?|marking|grade|score|assessment",
        "maths": r"maths?|algebra|square root|solve",
        "email": r"emails?",
        "meeting": r"meeting|minutes",
        "report": r"report|conversion|campaign",
        "naming": r"filenames?|rename",
        "delivery": r"delivery|package|zip",
    }.items():
        if re.search(r"\b(?:" + pattern + r")\b", text.casefold()):
            return family
    return "none"
