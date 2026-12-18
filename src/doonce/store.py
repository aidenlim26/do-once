"""One local store per OS user. A generation never repeats, including after forget."""

import hashlib
import json
import os
import sqlite3
from contextlib import contextmanager
from contextvars import ContextVar
from pathlib import Path
from stat import S_ISDIR, S_ISREG

SCHEMA = Path(__file__).with_name("migrations") / "001.sql"


class Problem(Exception):
    def __init__(self, code: str, hint: str):
        self.code, self.hint = code, hint
        super().__init__(hint)

    def result(self):
        return {"status": "error", "code": self.code, "hint": self.hint}


_trial = ContextVar("trial_directory", default=None)


@contextmanager
def using(directory):
    token = _trial.set(directory)
    try:
        yield
    finally:
        _trial.reset(token)


def root():
    if _trial.get() is not None:
        return _trial.get()
    test = os.getenv("DOONCE_TEST_DIR")
    if test is not None:
        path = Path(test)
        if not path.is_absolute():
            raise Problem("invalid_root", "Provide an absolute isolated test directory.")
        return path
    return Path.home() / "Library/Application Support/DoOnce"


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True).encode()).hexdigest()


def private_folder(path):
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    s = path.lstat()
    if (
        not S_ISDIR(s.st_mode)
        or s.st_uid != os.getuid()
        or s.st_mode & 0o077
        or not s.st_mode & 0o200
    ):
        raise Problem(
            "unsafe_directory", "Use a writable private folder owned by this user (0700)."
        )


def migrate(db):
    version = db.execute("PRAGMA user_version").fetchone()[0]
    if version == 0:
        # Recheck inside the transaction so concurrent first launches serialize.
        db.execute("BEGIN IMMEDIATE")
        if db.execute("PRAGMA user_version").fetchone()[0] == 0:
            for sql in SCHEMA.read_text().split(";"):
                if sql.strip():
                    db.execute(sql)
            db.execute("PRAGMA user_version=1")
        db.commit()
    elif version != 1:
        raise Problem(
            "schema_version", "Use a compatible DoOnce version. The store was left untouched."
        )


@contextmanager
def connection(write=False):
    opened = False
    db = None
    try:
        directory = root()
        private_folder(directory)
        path = directory / "rules.sqlite3"
        fd = os.open(path, os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600)
        try:
            info = os.fstat(fd)
            if (
                not S_ISREG(info.st_mode)
                or info.st_nlink != 1
                or info.st_uid != os.getuid()
                or info.st_mode & 0o077
                or not info.st_mode & 0o200
            ):
                raise Problem("unsafe_database", "Use the original private database.")
        finally:
            os.close(fd)
        db = sqlite3.connect(path, isolation_level=None, timeout=1.5)
        db.row_factory = sqlite3.Row
        db.execute("PRAGMA foreign_keys=ON")
        db.execute("PRAGMA secure_delete=ON")
        db.execute("PRAGMA trusted_schema=OFF")
        migrate(db)
        db.execute("BEGIN IMMEDIATE" if write else "BEGIN")
        opened = True
        yield db
        db.commit()
    except (sqlite3.Error, OSError) as exc:
        if opened and isinstance(exc, OSError):
            raise  # file errors inside the caller belong to the caller
        busy = getattr(exc, "sqlite_errorcode", None) in (
            sqlite3.SQLITE_BUSY,
            sqlite3.SQLITE_LOCKED,
        )
        raise Problem(
            "store_busy" if busy else "store_unavailable",
            "Retry with the same request ID. Check local storage and permissions.",
        ) from exc
    finally:
        if db is not None:
            db.close()  # also rolls back an incomplete transaction


def rows(db):
    return {
        r["key"]: dict(r)
        for r in db.execute(
            "SELECT h.* FROM current c JOIN history h ON c.revision=h.revision ORDER BY h.key"
        )
    }


def read():
    with connection() as db:
        return db.execute("SELECT id FROM meta").fetchone()[0], rows(db)


def active():
    return {k: r for k, r in read()[1].items() if not r["paused"]}


def mutate(changes, expected, request_id, source, action="update", features=None):
    """All or none, including receipts. Old replays cannot overwrite newer rules."""
    if not changes or len(request_id.strip()) not in range(1, 129):
        raise Problem(
            "invalid_request", "Supply a distinct non-empty request ID and a supported rule."
        )
    token = digest(request_id)
    signature = digest([action, changes, expected])
    with connection(True) as db:
        before = rows(db)
        previous = db.execute("SELECT fingerprint FROM requests WHERE id=?", (token,)).fetchone()
        if previous is not None:
            if previous[0] == "forgotten" and action == "forget":
                return {"status": "replayed", "rules": []}
            if previous[0] != signature:
                raise Problem(
                    "spent_id", "Use a new ID for a new action. This ID was used or retired."
                )
            return {"status": "replayed", "rules": [before[k] for k in changes if k in before]}
        conflicts = []
        for k, v in changes.items():
            old = before.get(k)
            actual = old["revision"] if old else 0
            if expected.get(k, 0) != actual and not (
                k not in expected and action == "update" and old and v == old["value"]
            ):
                conflicts.append({"key": k, "current_revision": actual})
            if action != "update" and not old:
                raise Problem("unknown_rule", "Inspect existing preferences first.")
        if conflicts:
            return {
                "status": "conflict",
                "conflicts": conflicts,
                "hint": "Recall first. Retry only a current direct correction with its observed revision.",
            }
        db.execute("INSERT INTO requests VALUES(?,?)", (token, signature))
        outcomes = {}
        for k, v in changes.items():
            old = before.get(k)
            db.execute("INSERT INTO affected VALUES(?,?)", (token, k))
            if action == "forget":
                db.execute("DELETE FROM current WHERE key=?", (k,))
                db.execute("DELETE FROM history WHERE key=?", (k,))
                db.execute(
                    "DELETE FROM feedback WHERE key=? OR id IN (SELECT id FROM affected WHERE key=?)",
                    (k, k),
                )
                db.execute(
                    "UPDATE requests SET fingerprint=NULL WHERE id IN (SELECT id FROM affected WHERE key=?)",
                    (k,),
                )
                db.execute(
                    "DELETE FROM affected WHERE id IN (SELECT id FROM affected WHERE key=?)", (k,)
                )
                db.execute("UPDATE requests SET fingerprint='forgotten' WHERE id=?", (token,))
                outcomes[k] = "forgotten"
                continue
            paused = old["paused"] if old else 0
            if action == "undo":
                last = db.execute(
                    "SELECT value,paused FROM history WHERE key=? ORDER BY revision DESC LIMIT 1 OFFSET 1",
                    (k,),
                ).fetchone()
                if not last:
                    raise Problem(
                        "no_history", "No earlier version exists. Use forget to remove this rule."
                    )
                v, paused = last
            elif action in ("pause", "resume"):
                v, paused = old["value"], int(action == "pause")
            elif action != "update":
                raise Problem("invalid_action", "Choose pause, resume, undo or forget.")
            if old and (v, paused) == (old["value"], old["paused"]):
                outcomes[k] = "unchanged"
            else:
                rev = db.execute("UPDATE meta SET clock=clock+1 RETURNING clock").fetchone()[0]
                db.execute(
                    "INSERT INTO history(revision,key,value,paused,source,event) VALUES(?,?,?,?,?,?)",
                    (rev, k, v, paused, source, action),
                )
                db.execute("INSERT OR REPLACE INTO current VALUES(?,?)", (k, rev))
                outcomes[k] = ("superseded" if old else "created") if action == "update" else action
            if features:
                db.execute(
                    "INSERT INTO feedback VALUES(?,?,?,?)",
                    (token, k, outcomes[k], json.dumps(features)),
                )
        current = rows(db)
        return {
            "status": next(iter(outcomes.values())) if len(outcomes) == 1 else "committed",
            "outcomes": outcomes,
            "rules": [current[k] for k in changes if k in current],
        }
