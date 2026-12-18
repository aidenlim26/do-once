import json
from io import BytesIO
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

import pytest

from doonce import pack, preferences, server, store
from doonce.checks.archive import entries
from doonce.checks.result import FAIL, OK, UNKNOWN
from scripts.fixtures import EXAMPLES, build, deck


def setup(tmp_path, allowed=True, rate="21.0%"):
    directory = build(tmp_path / "Selected Folder", rate)
    grant = pack.stage(directory, allowed)
    return directory, grant["selection"], directory / grant["destination"]


def test_block_repair_reinspect_reverse(tmp_path):
    d, t, z = setup(tmp_path, rate="24.0%")
    p = pack.inspect(t)
    assert p["status"] == FAIL and p["conversion"]["percentage_points"] == "+3.0"
    assert "preview_digest" not in p and not z.exists()
    next(d.rglob("*.pptx")).write_bytes(deck("21.0%"))
    p = pack.inspect(t)
    assert p["status"] == OK and not z.exists()
    digest = p["preview_digest"]
    assert server.export_pack(t, digest, False)["status"] == UNKNOWN and not z.exists()
    receipt = pack.inspect(t, "export", digest)
    assert receipt["exported"] and p["zip_bytes"] == z.stat().st_size
    assert pack.inspect(t, "audit")["sha256"] == receipt["sha256"]
    assert pack.inspect(t, "export", digest)["code"] == "destination_exists"
    with ZipFile(z) as f:
        assert set(f.namelist()) == {
            "Reports/Atlas_2026-12_Performance.pptx",
            "Supporting/Appendix.pdf",
        }
        for name in f.namelist():
            assert f.read(name) == (d / name).read_bytes()
    preferences.update("Use total visits as the denominator for campaign conversion.", "1", {}, "A")
    assert pack.inspect(t, "audit")["conversion"]["expected"] == "16.8%"
    assert pack.inspect(t, "export", digest)["status"] == FAIL


def test_capabilities(tmp_path):
    d, t, z = setup(tmp_path, False)
    digest = pack.inspect(t)["preview_digest"]
    assert server.export_pack(t, digest, True)["code"] == "export_denied"
    assert pack.inspect("/etc/passwd")["code"] == "selection_required"
    assert pack.inspect("0" * 32)["status"] == UNKNOWN
    pack.revoke(t)
    assert pack.inspect(t)["status"] == UNKNOWN
    assert not z.exists()


@pytest.mark.parametrize(
    "change", ["rules", "source", "manifest", "link", "missing", "subdir", "hardlink", "replaced"]
)
def test_bindings(tmp_path, change):
    d, t, z = setup(tmp_path)
    digest = pack.inspect(t)["preview_digest"]
    pdf = d / "Supporting/Appendix.pdf"
    if change == "rules":
        preferences.update("Use one decimal place for percentages in reports.", "a", {}, "B")
    elif change == "source":
        with open(d / "campaign.csv", "ab") as f:
            f.write(b"Test,2026-12,1,2,3\n")
    elif change == "manifest":
        with open(d / "delivery.json", "a") as f:
            f.write(" ")
    elif change == "link":
        pdf.unlink()
        pdf.symlink_to(d / "campaign.csv")
    elif change == "missing":
        pdf.unlink()
    elif change == "subdir":
        pdf.parent.rename(d / "real")
        (d / "Supporting").symlink_to(d / "real")
    elif change == "hardlink":
        (tmp_path / "extra").hardlink_to(pdf)
    elif change == "replaced":
        d.rename(tmp_path / "old")
        build(d, "21.0%")
    r = pack.inspect(t, "export", digest)
    assert r["status"] != OK and not z.exists()
    if change in ("source", "rules"):
        assert r["code"] == "stale_preview"


@pytest.mark.parametrize(
    "name",
    [
        "../out.pdf",
        "/etc/secret.pdf",
        "a//b.pdf",
        "a\\b.pdf",
        "Data.csv",
        "secret.xlsx",
        "supporting/appendix.PDF",
        "Supporting/Appendix.pdf",
        "x.zip",
        "a/../x.pdf",
        "a\u202eb.pdf",
    ],
)
def test_unsafe_manifest(tmp_path, name):
    d = build(tmp_path / "bad")
    f = d / "delivery.json"
    spec = json.loads(f.read_bytes())
    spec["allowed_and_required"].append(name)
    f.write_text(json.dumps(spec))
    with pytest.raises(store.Problem):
        pack.stage(d, True)


@pytest.mark.parametrize(
    "entry", ["../a.pdf", "/absolute", "extra.csv", "A.PDF", "nested.zip", "link", "expansion"]
)
def test_bad_archives(entry):
    data = BytesIO()
    with ZipFile(data, "w", ZIP_DEFLATED) as z:
        z.writestr("a.pdf", b"a")
        if entry == "link":
            link = ZipInfo("link")
            link.external_attr = 0o120777 << 16
            z.writestr(link, "/private")
        else:
            z.writestr(entry, b"a" * 300000 if entry == "expansion" else b"x")
    if entry == "extra.csv":
        spec = pack.Manifest.model_validate_json((EXAMPLES / "delivery.json").read_text())
        r = pack.audit(data.getvalue(), spec, {})
        assert (
            r["status"] == FAIL
            and r["issues"]["forbidden"] == ["extra.csv"]
            and len(r["issues"]["missing"]) == 2
        )
    else:
        with pytest.raises(ValueError):
            entries(data.getvalue())


def test_limit_and_interruption(tmp_path, monkeypatch):
    d, t, z = setup(tmp_path)
    preview = pack.inspect(t)

    def fail(_fd):
        raise OSError("disk full")

    monkeypatch.setattr(pack.os, "fsync", fail)
    assert pack.inspect(t, "export", preview["preview_digest"])["status"] != OK
    assert not z.exists() and not list(d.glob(".doonce-*"))
    spec = d / "delivery.json"
    spec.write_text(spec.read_text().replace("20000000", str(preview["zip_bytes"] - 1)))
    new = pack.stage(d, True)["selection"]
    assert pack.inspect(new)["code"] == "archive_size"
