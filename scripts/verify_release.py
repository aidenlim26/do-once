"""Test the distributed kit in a clean, offline-style GUI environment. No installer runs."""

import csv
import json
import subprocess
import tempfile
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile

from .build import DIST, HOSTS, PREFIX


def verify():
    for row in (DIST / "SHA256SUMS").read_text().splitlines():
        checksum, name = row.split("  ")
        assert checksum == sha256((DIST / name).read_bytes()).hexdigest()
    with tempfile.TemporaryDirectory(prefix="Fresh DoOnce Release ") as tmp:
        base = Path(tmp)
        with ZipFile(DIST / (PREFIX + "-macOS-arm64.zip")) as z:
            z.extractall(base)
            for name in ("Blind Test.command", "Check Activity.command"):
                assert z.getinfo(PREFIX + "/" + name).external_attr >> 16 & 0o111
        kit = base / PREFIX
        home = base / "Test Home"
        home.mkdir()
        env = {
            "HOME": str(home),
            "PATH": "/usr/bin:/bin",
            "TMPDIR": tmp,
            "DOONCE_TEST_DIR": str(home / "Isolated Data"),
        }

        def run(*args, as_json=False, answers=None):
            r = subprocess.run(
                ["/bin/sh", kit / "doonce", *args],
                env=env,
                cwd=base,
                text=True,
                input=answers,
                capture_output=True,
                timeout=150,
            )
            if r.returncode:
                raise RuntimeError(r.stderr[-1500:] + r.stdout[-500:])
            return json.loads(r.stdout) if as_json else r.stdout

        for host, file in HOSTS.items():
            assert (kit / file).read_bytes() == (DIST / file).read_bytes()
            with ZipFile(kit / file) as z:
                names = set(z.namelist())
                assert {
                    "server/main.py",
                    "server/doonce/migrations/001.sql",
                    "server/lib/mcp/__init__.py",
                } <= names
                assert not any(
                    n.startswith(("tasks/", "reference/", "tests/", "docs/", "examples/", ".git/"))
                    or n.endswith((".pyc", ".sqlite3"))
                    for n in names
                )
                assert z.testzip() is None
                versions = json.loads(z.read("server/dependencies.json"))
                assert versions["mcp"] == "1.30.0" and "pytest" not in versions
        assert not (home / "Isolated Data").exists()
        print(run("smoke").strip(), flush=True)
        print(
            run("demo", "--output", base / "Saved Demo").split("Synthetic evidence")[0].strip(),
            flush=True,
        )
        assert not (home / "Isolated Data").exists()
        preview = (base / "Saved Demo/Report.html").read_text()
        assert all(
            text in preview for text in ["24.0%", "21.0%", "16.8%", "15/20", "Failed", "Verified"]
        )
        dashboard = (base / "Saved Demo/Activity.html").read_text()
        assert all(
            t in dashboard
            for t in [
                "update_preference",
                "recall_preferences",
                "inspect_delivery",
                "delivery held",
                "r1",
            ]
        )
        blind = (base / "Saved Demo/Blind.html").read_text()
        assert all(t in blind for t in ["16.9%", "11.6%", "Matched", "Verified", "Synthetic SDK"])
        empty = base / "Empty capture.html"
        run("activity", "--capture", empty, answers="\n")
        assert "No tool receipts recorded" in empty.read_text()
        control = base / "No host.html"
        run("probe", control, answers="16.9%\n16.9%\n")
        assert control.read_text().count("No receipt") == 4
        assert not (home / "Isolated Data/rules.sqlite3").exists()
        doctor = run("doctor", as_json=True)
        assert doctor["rules"] == 0 and doctor["mcp"] == "1.30.0"
        print("Kit Python", doctor["python"], "SDK", doctor["mcp"], flush=True)
        run("set", "Put the score first")
        # A fresh copy in a different bundle directory must find the original data.
        kit = base / "Upgrade path"
        with ZipFile(DIST / (PREFIX + "-macOS-arm64.zip")) as z:
            z.extractall(kit)
        kit = kit / PREFIX
        assert run("doctor", as_json=True)["installation"] == doctor["installation"]
        assert run("recall", "marking", as_json=True)[0]["value"] == "first"
        run("forget", "mark.order", "1")
        assert run("list", as_json=True) == []
        assert (
            run("names", "--date", "iso", "4 Dec 2026 - Report.pdf", as_json=True)["status"]
            == "verified"
        )
        run("catalog", base / "Catalog")
        assert (base / "Catalog/plugins/doonce/plugin.json").is_file()
        assert not (home / ".agents").exists()
        run("fixtures", base / "Campaign")
        token = run("stage", base / "Campaign", as_json=True)["selection"]
        assert run("revoke", token, as_json=True)["status"] == "revoked"
        report = run("benchmark", as_json=True)
        assert report["correction_rules"]["false_positive"] == 0
        rows = list(csv.DictReader((kit / "evaluation/results-template.csv").open()))
        assert len(rows) == 100 and all(r["status"] == "NOT_RUN" for r in rows)
        print(
            "PASS. Checksums, CLI, catalog, relocation, test-store isolation, staging, benchmark and untouched trial log."
        )


if __name__ == "__main__":
    verify()
