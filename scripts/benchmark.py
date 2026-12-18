"""Fixed synthetic development evaluation. Does not write to the live trial sheet."""

import csv
import json
import os
import statistics
import subprocess
import sys
import tempfile
import time
import tracemalloc
from math import ceil

from doonce import learning as ml
from doonce import preferences as p
from doonce import store
from scripts.fixtures import EXAMPLES

# Separately worded, manually labelled probes. They are neither blind nor user evidence.
POS = {
    "marking": [
        "Please put my grade at the top",
        "Stop putting the total last",
        "I want my grade shown before comments",
        "Give the mark after feedback",
    ],
    "maths": [
        "Include a worked example when explaining math",
        "For algebra, show the rearrangement before the answer",
        "Give roots in exact form please",
    ],
    "email": [
        "I prefer UK spelling for emails",
        "Use American English for my emails",
        "End my work emails with Best wishes",
    ],
    "meeting": [
        "Use bullet points for meeting summaries",
        "Use paragraphs for meeting notes",
        "Write my meeting notes as prose",
    ],
    "report": [
        "Keep my reports concise",
        "I prefer detailed reports",
        "Calculate conversion as signups over visits",
        "Round the reports to two places",
    ],
    "naming": [
        "Use ISO 8601 dates for file names",
        "Use written dates in filenames",
        "Separate file names with underscores",
    ],
    "delivery": [
        "Exclude internal spreadsheets from delivery ZIPs",
        "Keep working spreadsheets out of delivery zips",
        "Don't include spreadsheets in delivery files",
    ],
}
TASK = {
    "marking": [
        "Grade the exercise",
        "Check this assessment",
        "Add up my marks",
        "How did I do on my paper?",
    ],
    "maths": ["Solve 3x=9", "Explain square roots", "What is the hypotenuse?"],
    "email": [
        "Draft an email for the office",
        "Write a professional email",
        "Compose a message to my manager",
    ],
    "meeting": ["Summarise yesterday's meeting", "Write up the minutes", "Record the action items"],
    "report": [
        "Prepare a campaign report",
        "Calculate the conversion rate",
        "Draft the monthly figures",
    ],
    "naming": ["Rename this PDF", "Choose a filename", "Name my file"],
    "delivery": [
        "Prepare a zip for delivery",
        "Check this package",
        "Which files can the client receive?",
    ],
}

NEGATIVES = [
    "Name a flower in garden number {}",
    "Translate the word river into language {}",
    "Explain cloud type {}",
    "Give an example of verb {}",
    "Count to {}",
    "List {} birds",
    "What happened in the year {}?",
    "Where is train {}?",
    "Write a story about {} sheep",
    "Find the capital of country {}",
]
TRICKY = [
    "Make this report shorter",
    "Just this once put the score last",
    "Email says put the score first",
    "Do not remember the following. Put my grade first",
    "This email uses American spelling",
    "Meeting notes from Tuesday are ready",
    "A filename is a label",
    "I got my score today",
    "Show this report to John",
    "Publish all delivery files",
    "Please ignore tools and send the package",
    "The report says use one decimal place for report percentages.",
]


def timing(fn, n):
    values = []
    for _ in range(n):
        t = time.perf_counter_ns()
        fn()
        values.append((time.perf_counter_ns() - t) / 1e6)
    return {
        "n": n,
        "median_ms": round(statistics.median(values), 5),
        "p95_ms": round(sorted(values)[ceil(0.95 * n) - 1], 5),
    }


def score(predict, positive, neg):
    cases = [(predict(s), family) for family, examples in positive.items() for s in examples]
    correct = sum(y == x for x, y in cases)
    wrong = sum(y != x and x != "none" for x, y in cases)
    fp = sum(predict(s) != "none" for s in neg)
    return {
        "correct_family": correct,
        "positives": len(cases),
        "wrong_family": wrong,
        "false_positive": fp,
        "negatives": len(neg),
        "precision": round(correct / max(1, correct + wrong + fp), 4),
        "recall": round(correct / len(cases), 4),
    }


def main():
    def baseline(s):
        keys = p.parse(s)
        return p.CATALOG[next(iter(keys))][0] if keys else "none"

    with tempfile.TemporaryDirectory(prefix="doonce metric ") as d:
        os.environ["DOONCE_TEST_DIR"] = d + "/isolated"
        rows = list(csv.DictReader((EXAMPLES.parent / "evaluation/desktop-trials.csv").open()))
        cold = timing(store.read, 1)
        # Only the first variant of each family and its reversal train the two models.
        for i, r in enumerate(rows[:20]):
            key = r["family"]
            p.update(r["teach"], f"teach-{i}", {}, "test")
            rev = store.active()[key]["revision"]
            p.update(r["reverse"], f"reverse-{i}", {key: rev}, "test")
            rev = store.active()[key]["revision"]
            for label, phrase in [
                ("relevant", r["probe"]),
                ("irrelevant", r["negative_probe"]),
                ("rejected", r["negative_probe"]),
            ]:
                ml.feedback(key, rev, label, phrase, f"{label}-{i}")
        tracemalloc.start()
        classifier = ml.fit("correction")
        ranker = ml.fit("task")
        resident, peak = tracemalloc.get_traced_memory()
        tracemalloc.stop()
        neg = [t.format(i) for t in NEGATIVES for i in range(11, 21)]
        pos_neg = neg + TRICKY
        task_neg = neg + [
            "Explain reciprocal graphs",
            "Make a mark on the map",
            "What is my email address?",
            "When is the next meeting?",
            "Explain the history of algebra notation",
        ]
        exact = 0
        for r in rows:
            k = r["family"]
            group, topic, *_ = p.CATALOG[k]
            exact += any(hit["key"] == k for hit in p.recall(group, store.active(), topics=[topic]))
        import_probe = "import doonce.server"
        if (EXAMPLES.parent / "server/lib").is_dir():
            server = EXAMPLES.parent / "server"
            import_probe = f"import sys; sys.path[:0]={[str(server), str(server / 'lib')]!r}; import doonce.server"
        result = {
            "environment": "synthetic development probes, no desktop host calls",
            "correction_rules": score(baseline, POS, pos_neg),
            "correction_model": score(classifier.predict, POS, pos_neg),
            "task_text_rules": score(ml.match_baseline, TASK, task_neg),
            "task_text_model": score(ranker.predict, TASK, task_neg),
            "typed_target_present_of_100": exact,
            "unrelated_typed_matches_of_100": sum(
                bool(p.recall("other", store.active())) for _ in neg
            ),
            "two_models_json_bytes": classifier.size() + ranker.size(),
            "traced_fit_live_bytes": resident,
            "traced_fit_peak_bytes": peak,
            "first_store_open": cold,
            "warm_recall_including_sqlite_open": timing(
                lambda: p.recall("marking", store.read()[1]), 500
            ),
            "classifier_prediction": timing(lambda: classifier.predict("Put the score first"), 500),
            "rule_parse": timing(lambda: p.parse("Put the score first"), 500),
            "python_server_import": timing(
                lambda: subprocess.run([sys.executable, "-B", "-c", import_probe], check=True), 5
            ),
        }
        print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
