"""Opt-in local receipts. Never record arguments, answers, rule values or paths."""

import json
import math
import os
import re
import secrets
import stat
import time

from . import __version__, store

LIMIT = 1 << 20
TOOLS = {
    "update_preference",
    "manage_preference",
    "recall_preferences",
    "inspect_preferences",
    "verify_output",
    "inspect_delivery",
    "export_pack",
}
CLIENTS = {"chatgpt-desktop", "claude-desktop", "A", "B", "test", "local"}


def configure(mode):
    path = store.root()
    flag = path / "trace.enabled"
    if mode == "on":
        store.private_folder(path)
        try:
            fd = os.open(flag, os.O_CREAT | os.O_EXCL | os.O_WRONLY | os.O_NOFOLLOW, 0o600)
            os.close(fd)
        except FileExistsError:
            if not enabled():
                raise store.Problem("unsafe_flag", "Check the private trace flag.")
    if mode == "off" and path.exists():
        store.private_folder(path)
        flag.unlink(missing_ok=True)
    return {"enabled": enabled(), "file": str(path / "events.jsonl"), "limit": LIMIT}


def private(st):
    return (
        stat.S_ISREG(st.st_mode)
        and st.st_uid == os.getuid()
        and st.st_nlink == 1
        and not st.st_mode & 0o077
    )


def enabled():
    try:
        return private((store.root() / "trace.enabled").lstat())
    except FileNotFoundError:
        return False


def record(tool, client, receipt, start, *, fixture=False):
    try:
        if not enabled():
            return
        directory = store.root()
        store.private_folder(directory)
        revisions = {r["revision"] for r in receipt.get("rules", [])}
        for part in (receipt, receipt.get("conversion", {})):
            revisions.update(part.get("rule_revisions", {}).values())
        event = dict(
            utc=int(time.time()),
            tool=tool,
            client=client,
            version=__version__,
            id=receipt.get("receipt_id") or secrets.token_hex(6),
            ms=round((time.perf_counter() - start) * 1000, 2),
            status=receipt.get("status", "ok"),
            code=receipt.get("code"),
            revisions=sorted(revisions),
            basis=receipt.get("basis"),
        )
        if fixture:
            event["fixture"] = True
        line = (json.dumps(event) + "\n").encode()
        fd = os.open(
            directory / "events.jsonl",
            os.O_CREAT | os.O_WRONLY | os.O_APPEND | os.O_NOFOLLOW | os.O_NONBLOCK,
            0o600,
        )
        try:
            st = os.fstat(fd)
            if private(st) and st.st_size < LIMIT - 1024 and len(line) <= 1024:
                if os.write(fd, line) == len(line):
                    receipt["receipt_id"] = event["id"]
        finally:
            os.close(fd)
    except (OSError, store.Problem):
        return  # diagnostics must not change the outcome of a committed operation


def valid(event):
    """Accept v1 rows too. Refuse unknown fields and malformed or unbounded data."""
    return (
        isinstance(event, dict)
        and not event.keys()
        - {
            "utc",
            "tool",
            "client",
            "version",
            "id",
            "ms",
            "status",
            "code",
            "revisions",
            "basis",
            "fixture",
        }
        and type(event.get("utc")) is int
        and 0 <= event["utc"] < 4102444800
        and type(event.get("ms")) in (int, float)
        and 0 <= event["ms"] < 1e12
        and math.isfinite(event["ms"])
        and event.get("tool") in TOOLS
        and event.get("client") in CLIENTS
        and re.fullmatch("[a-z_]{1,64}", event["status"])
        and all(
            event.get(k) is None or re.fullmatch("[a-z_0-9]{1,64}", event[k])
            for k in ("code", "basis")
        )
        and re.fullmatch("[0-9a-f]{12}", event.get("id", "0" * 12))
        and re.fullmatch(r"[0-9.]{1,20}", event.get("version", "0.1.0"))
        and isinstance(event.get("revisions"), list)
        and all(type(v) is int and 0 < v < 2**63 for v in event["revisions"])
        and isinstance(event.get("fixture", False), bool)
    )


def snapshot():
    path = store.root()
    rows = []
    info = dict(enabled=False, full=False, skipped=0, events=rows)
    if not path.exists():
        return info
    store.private_folder(path)
    info["enabled"] = enabled()
    try:
        fd = os.open(path / "events.jsonl", os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except FileNotFoundError:
        return info
    with os.fdopen(fd, "rb") as f:
        st = os.fstat(fd)
        if not private(st):
            raise store.Problem("unsafe_trace", "Check ownership and permissions of the trace.")
        info["full"] = st.st_size >= LIMIT - 1024
        data = f.read(LIMIT)
    for line in data.splitlines():
        try:
            if len(line) <= 1024:
                event = json.loads(line)
                if valid(event):
                    rows.append(event)
                    continue
        except (KeyError, ValueError, TypeError, RecursionError):
            pass
        info["skipped"] += 1
    return info
