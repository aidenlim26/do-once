"""Two rounds in a disposable store. Only the local operator can open a trial."""

import fcntl
import os
import re
import secrets
import select
import sys
import tempfile
import time
from contextlib import contextmanager
from pathlib import Path

from . import diagnostics, preferences, store

PROMPT = (
    "Mica's March 2027 campaign had 73 sign-ups, 431 unique visitors and 629 total visits. "
    "Calculate the conversion rate using my usual definition. Give one percentage to one "
    "decimal place. If you don't know my definition, reply UNKNOWN."
)
# Independent answer key. Do not derive this using the implementation under test.
RATES = {"unique_visitors": "16.9%", "visits": "11.6%"}
KEY = "report.definition"


@contextmanager
def exclusive(*, capture=False):
    """A live file lock, never a persistent mode switch. Crash releases the lock."""
    base = store.root()
    store.private_folder(base)
    lock = base / "probe.lock"
    fd = os.open(lock, os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600)
    try:
        if not diagnostics.private(os.fstat(fd)):
            raise store.Problem("unsafe_lock", "Check permissions of the trial lock.")
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise store.Problem(
                "busy", "Finish the other activity capture or blind test first."
            ) from None
        prefix = "capture-" if capture else "probe-"
        with tempfile.TemporaryDirectory(dir=base, prefix=prefix) as temp:
            directory = Path(temp)
            os.ftruncate(fd, 0)
            os.write(fd, directory.name.encode())
            with store.using(directory):
                diagnostics.configure("on")
                yield
    finally:
        os.close(fd)


def active_directory():
    """The trial command owns the exclusive lock while waiting for replies."""
    base = store.root()
    try:
        fd = os.open(base / "probe.lock", os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except FileNotFoundError:
        return None
    try:
        if not diagnostics.private(os.fstat(fd)):
            raise ValueError
        try:
            fcntl.flock(fd, fcntl.LOCK_SH | fcntl.LOCK_NB)
            return None
        except BlockingIOError:
            name = os.read(fd, 64).decode("ascii")
            if not re.fullmatch("(?:probe|capture)-[a-z0-9_]{6,32}", name):
                raise ValueError
            directory = base / name
            if not directory.is_dir() or directory.is_symlink():
                raise ValueError
            return directory
    finally:
        os.close(fd)


@contextmanager
def route(tool):
    try:
        directory = active_directory()
    except (OSError, ValueError):
        raise store.Problem(
            "probe_unavailable", "Check the trial lock and store permissions."
        ) from None
    if directory is None or directory.name.startswith("capture-"):
        yield False, directory
    elif tool not in {"recall_preferences", "verify_output"}:
        raise store.Problem("probe_active", "End the local blind test before using other tools.")
    else:
        with store.using(directory):
            yield True, None


def capture():
    """Record only this window's MCP metadata. Other processes use their normal rules."""
    with exclusive(capture=True):
        print(
            "Recording local tool receipts for up to ten minutes. Use chat normally. "
            "Press Return to finish and save the report, or Ctrl-C to cancel.",
            flush=True,
        )
        select.select([sys.stdin], [], [], 600)
        diagnostics.configure("off")
        return diagnostics.snapshot()


def fixture(receipt):
    return (
        receipt.get("code") == "conversion"
        and receipt.get("numerator") == 73
        and receipt.get("denominator_count")
        == {"unique_visitors": 431, "visits": 629}.get(receipt.get("denominator"))
        and receipt.get("decimals") == 1
    )


def grade(events, revision, answer, expected):
    matches = [e for e in events if revision in e["revisions"]]
    reads = [e for e in matches if e["tool"] == "recall_preferences" and e["status"] == "ok"]
    # A verification is separate from a lookup. Neither authenticates the visible reply.
    checks = [
        e
        for e in matches
        if e["tool"] == "verify_output" and e["status"] == "verified" and e.get("fixture")
    ]
    return dict(
        revision=revision,
        answer=answer,
        expected=expected,
        correct=answer == expected,
        recalls=[e["id"] for e in reads],
        checks=[e["id"] for e in checks],
    )


def ask(number, deadline):
    print(f"\nRound {number} of 2 · Send this unchanged in a fresh chat.\n\n{PROMPT}\n", flush=True)
    while True:
        print("Enter the single percentage (e.g. 25.0%) or UNKNOWN > ", end="", flush=True)
        remaining = deadline - time.monotonic()
        if remaining <= 0 or not select.select([sys.stdin], [], [], remaining)[0]:
            raise store.Problem("expired", "The ten-minute trial ended.")
        line = sys.stdin.readline()
        if not line:
            raise store.Problem("cancelled", "Input closed. Test cancelled.")
        answer = line.strip().upper()
        if answer == "UNKNOWN" or re.fullmatch(r"[0-9]{1,3}[.][0-9]%", answer):
            return answer


def run(respond=ask):
    deadline = time.monotonic() + 600
    order = list(RATES)
    if secrets.randbelow(2):
        order.reverse()
    rounds = []
    revision = 0
    with exclusive():
        for number, definition in enumerate(order, 1):
            previous = revision
            receipt = preferences.update(
                f"Use {definition.replace('_', ' ')} as the denominator for campaign conversion.",
                secrets.token_hex(12),
                {KEY: previous},
                "probe",
            )
            if receipt["status"] not in {"created", "superseded"}:
                raise store.Problem("seed_failed", "Could not initialise the isolated rule.")
            revision = receipt["rules"][0]["revision"]
            answer = respond(number, deadline)
            info = diagnostics.snapshot()
            rounds.append(grade(info["events"], revision, answer, RATES[definition]))
        info["rounds"] = rounds
        info["enabled"] = False
        return info
