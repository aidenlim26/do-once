"""Build offline kits from the locked production dependency closure. No host installation."""

import argparse
import json
import platform
import shutil
import subprocess
import sys
import tempfile
import tomllib
from hashlib import sha256
from importlib.metadata import distribution
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

import jsonschema
from packaging.requirements import Requirement
from packaging.utils import canonicalize_name

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / "dist"
PROJECT = tomllib.loads((ROOT / "pyproject.toml").read_text())["project"]
VERSION = PROJECT["version"]
PREFIX = f"DoOnce-{VERSION}"
HOSTS = {"chatgpt": f"{PREFIX}-ChatGPT.zip", "claude": f"{PREFIX}-Claude.mcpb"}
BLOCKED = {
    "__pycache__",
    ".pytest_cache",
    ".DS_Store",
    "node_modules",
    ".git",
    ".venv",
    ".ruff_cache",
}
FORBID_SUFFIX = (".pyc", ".sqlite", ".sqlite3", ".log", ".pyo")
COMPANION_GUIDES = (
    "companion/README.md",
    "companion/PRIVACY.md",
    "companion/VERIFICATION.md",
    "companion/Resources/Try It",
)
SOURCE_DIRS = ("docs", "scripts", "adapters", "src", "tests", "evaluation", "examples")
SOURCE_FILES = (
    *COMPANION_GUIDES,
    "README.md",
    "CONTRIBUTING.md",
    "pyproject.toml",
    "uv.lock",
    "package.json",
    "package-lock.json",
    ".gitignore",
)


def deps(dest):
    versions = {
        p["name"]: p["version"] for p in tomllib.loads((ROOT / "uv.lock").read_text())["package"]
    }
    seen = set()

    def install(requirement):
        req = Requirement(requirement)
        if req.marker and not req.marker.evaluate({"extra": ""}):
            return
        key = canonicalize_name(req.name)
        if key in seen:
            return
        seen.add(key)
        dist = distribution(req.name)
        assert dist.version == versions[key] and dist.version in req.specifier, (key, dist.version)
        for item in dist.files:
            rel = Path(item)
            if (
                rel.is_absolute()
                or ".." in rel.parts
                or "__pycache__" in rel.parts
                or rel.suffix in (".pyc", ".pyo", ".pth")
                or rel.name in ("direct_url.json", "RECORD", "INSTALLER", "REQUESTED")
            ):
                continue
            original = Path(dist.locate_file(item))
            assert original.is_file() and not original.is_symlink(), rel
            path = dest / rel
            path.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(original, path)
        for dep in dist.requires or []:
            install(dep)

    for req in PROJECT["dependencies"]:
        install(req)
    (dest.parent / "dependencies.json").write_text(
        json.dumps({k: versions[k] for k in sorted(seen)}, indent=2)
    )


def copy(source, dest):
    if source.is_dir():
        shutil.copytree(
            source,
            dest,
            dirs_exist_ok=True,
            ignore=shutil.ignore_patterns(*BLOCKED, "*.pyc", "*.sqlite*", "*.log"),
        )
    else:
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, dest)


def bundle(source, out, prefix=""):
    temp = out.with_suffix(".tmp")
    with ZipFile(temp, "w", compression=ZIP_DEFLATED) as z:
        for p in sorted(source.rglob("*")):
            rel = p.relative_to(source)
            assert not p.is_symlink(), p
            if not p.is_file():
                continue
            assert not BLOCKED.intersection(rel.parts) and not rel.name.endswith(FORBID_SUFFIX), rel
            data = p.read_bytes()
            if str(Path.home()).encode() in data or str(ROOT).encode() in data:
                raise ValueError(f"Local path in {rel}")
            item = ZipInfo(prefix + rel.as_posix(), (2026, 12, 18, 0, 0, 0))
            item.external_attr = (
                0o100755
                if rel.name
                in ("doonce", "Demo.command", "Blind Test.command", "Check Activity.command")
                else 0o100644
            ) << 16
            z.writestr(item, data, compress_type=ZIP_DEFLATED)
    with ZipFile(temp) as z:
        assert z.testzip() is None
    temp.replace(out)
    print(out.name, out.stat().st_size, "bytes")


def adapters(workspace, server):
    for host, name in HOSTS.items():
        target = workspace / host
        copy(ROOT / "adapters" / host, target)
        copy(server, target / "server")
        if host == "claude":
            manifest = target / "manifest.json"
            assert json.loads(manifest.read_text())["version"] == VERSION
            subprocess.run([ROOT / "node_modules/.bin/mcpb", "validate", manifest], check=True)
        else:
            for kind in ("plugin", "mcp"):
                data = json.loads((target / (kind + ".json")).read_text())
                schema = json.loads((ROOT / "scripts/schemas" / (kind + ".json")).read_text())
                jsonschema.validate(data, schema)
                assert data["$schema"] == schema["$id"]
            assert json.loads((target / "plugin.json").read_text())["version"] == VERSION
            assert (target / "skills/doonce/SKILL.md").is_file()
        bundle(target, DIST / name)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--adapters-only", action="store_true")
    args = parser.parse_args()
    if (sys.platform, platform.machine(), sys.version_info[:2]) != ("darwin", "arm64", (3, 13)):
        raise SystemExit("Build these Apple Silicon adapters with CPython 3.13 on macOS.")
    DIST.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="DoOnce build ") as d:
        tmp = Path(d)
        kit = tmp / "kit"
        server = kit / "server"
        copy(ROOT / "src/doonce", server / "doonce")
        copy(ROOT / "adapters/launcher.py", server / "main.py")
        deps(server / "lib")
        adapters(tmp, server)
        if args.adapters_only:
            return
        for name in HOSTS.values():
            copy(DIST / name, kit / name)
        for path in [
            *COMPANION_GUIDES,
            "README.md",
            "CONTRIBUTING.md",
            "docs",
            "examples",
            "evaluation",
            *[
                "scripts/" + n
                for n in [
                    "client.py",
                    "transport.py",
                    "fixtures.py",
                    "demo.py",
                    "report.py",
                    "__init__.py",
                    "benchmark.py",
                ]
            ],
        ]:
            copy(ROOT / path, kit / path)
        for name in [
            "run.py",
            "doonce",
            "Demo.command",
            "Blind Test.command",
            "Check Activity.command",
            "catalog.py",
        ]:
            copy(ROOT / "adapters" / name, kit / name)
        bundle(kit, DIST / (PREFIX + "-macOS-arm64.zip"), PREFIX + "/")
        clean = tmp / "source"
        for path in SOURCE_DIRS + SOURCE_FILES:
            copy(ROOT / path, clean / path)
        bundle(clean, DIST / (PREFIX + "-source.zip"), PREFIX + "-source/")
        with (DIST / "SHA256SUMS").open("w") as f:
            for path in sorted(DIST.glob(PREFIX + "-*")):
                if path.suffix in (".zip", ".mcpb"):
                    print(sha256(path.read_bytes()).hexdigest(), path.name, sep="  ", file=f)


if __name__ == "__main__":
    main()
