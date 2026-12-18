"""Explicit, local-only diagnostics of tool receipts. No host or chat observation."""

import json
import os
import stat
import time

from . import store


def configure(mode):
    path = store.root()
    store.private_folder(path)
    flag = path / "trace.enabled"
    if mode == "on":
        fd = os.open(flag, os.O_CREAT | os.O_EXCL | os.O_WRONLY | os.O_NOFOLLOW, 0o600)
        os.close(fd)
    if mode == "off":
        flag.unlink(missing_ok=True)
    return {"enabled": flag.is_file(), "file": str(path / "events.jsonl"), "limit": 1048576}


def record(tool, client, receipt, start):
    try:
        directory = store.root()
        if not (directory / "trace.enabled").is_file():
            return
        store.private_folder(directory)
        event = dict(
            utc=int(time.time()),
            tool=tool,
            client=client,
            ms=round((time.perf_counter() - start) * 1000, 2),
            status=receipt.get("status", "ok"),
            code=receipt.get("code"),
            revisions=[r["revision"] for r in receipt.get("rules", [])],
        )
        fd = os.open(
            directory / "events.jsonl",
            os.O_CREAT | os.O_WRONLY | os.O_APPEND | os.O_NOFOLLOW | os.O_NONBLOCK,
            0o600,
        )
        try:
            st = os.fstat(fd)
            if (
                stat.S_ISREG(st.st_mode)
                and st.st_uid == os.getuid()
                and st.st_nlink == 1
                and not st.st_mode & 0o077
                and st.st_size < 1047552
            ):
                os.write(fd, (json.dumps(event) + "\n").encode())
        finally:
            os.close(fd)
    except (OSError, store.Problem):
        return  # optional diagnostics cannot change a committed receipt
