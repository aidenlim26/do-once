"""User-selected local campaign folders. MCP receives a random capability, never a path."""

import json
import os
import re
import secrets
import stat
from contextlib import contextmanager
from io import BytesIO
from pathlib import Path
from typing import Literal
from zipfile import ZIP_STORED, ZipFile

from pydantic import BaseModel, ConfigDict, Field, ValidationError, model_validator

from . import store
from .checks import campaign
from .checks.archive import LIMIT, entries
from .checks.names import canonical, safe_part, safe_relative
from .checks.result import FAIL, OK, VERSION, checksum, missing, result

DIR = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW
FORBIDDEN = {".csv", ".xls", ".xlsm", ".xlsx"}
SCOPE = "Approved paths, sizes, byte identity and one campaign rate. Embedded content and metadata unchecked."


class Manifest(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True)
    client: str = Field(max_length=64)
    period: str = Field(pattern=r"^[1-9][0-9]{3}-(0[1-9]|1[012])$")
    metric: Literal["conversion"]
    source: str
    numerator: Literal["signups"]
    denominator: Literal["unique_visitors", "visits"]
    percentage_decimals: int = Field(ge=0, le=4)
    rounding: Literal["ROUND_HALF_UP"]
    archive_name: str
    size_limit_bytes: int = Field(ge=1, le=LIMIT)
    allowed_and_required: list[str] = Field(min_length=2, max_length=32)
    forbidden_extensions: list[str] = Field(max_length=64)

    @model_validator(mode="after")
    def validate_names(self):
        if not safe_part(self.archive_name) or not self.archive_name.endswith(".zip"):
            raise ValueError("archive_name")
        if not safe_relative(self.source) or not self.source.endswith(".csv"):
            raise ValueError("source")
        if not all(re.fullmatch(r"\.[a-zA-Z0-9]{1,12}", e) for e in self.forbidden_extensions):
            raise ValueError("forbidden_extensions")
        seen = set()
        extensions = []
        for path in self.allowed_and_required:
            ext = Path(path).suffix.casefold()
            key = canonical(path)
            if (
                not safe_relative(path)
                or key in seen
                or ext not in (".pptx", ".pdf")
                or ext in self.forbidden
                or any(key.startswith(p + "/") or p.startswith(key + "/") for p in seen)
            ):
                raise ValueError("invalid_delivery_path")
            seen.add(key)
            extensions.append(ext)
        if extensions.count(".pptx") != 1 or ".pdf" not in extensions:
            raise ValueError("one_presentation_and_pdf_required")
        return self

    @property
    def forbidden(self):
        return FORBIDDEN | {x.casefold() for x in self.forbidden_extensions}

    @property
    def slide(self):
        return next(n for n in self.allowed_and_required if n.lower().endswith(".pptx"))


def unique_fields(pairs):
    if len(dict(pairs)) != len(pairs):
        raise ValueError("duplicate fields")
    return dict(pairs)


@contextmanager
def directory(path):
    fd = os.open(path, DIR)
    try:
        yield fd
    finally:
        os.close(fd)


def selected(fd, name, cap):
    if not safe_relative(name):
        raise ValueError("unsafe_path")
    parts = name.split("/")
    parent = os.dup(fd)
    try:
        for p in parts[:-1]:
            child = os.open(p, DIR, dir_fd=parent)
            os.close(parent)
            parent = child
        datafd = os.open(parts[-1], os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=parent)
        with os.fdopen(datafd, "rb") as f:
            info = os.fstat(f.fileno())
            if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1 or info.st_uid != os.getuid():
                raise ValueError("unsafe_file")
            if not 0 < info.st_size <= cap:
                raise ValueError("file_size")
            data = f.read(cap + 1)
            if len(data) != info.st_size:
                raise ValueError("source_changed")
            return data
    finally:
        os.close(parent)


def manifest(fd):
    data = selected(fd, "delivery.json", 16384)
    return Manifest.model_validate(json.loads(data, object_pairs_hook=unique_fields)), checksum(
        data
    )


def grants():
    return store.root() / "Selections"


def stage(path, allow_export=False, denominator=None, decimals=None):
    """Only available to a local human through the CLI. Bind the directory inode and manifest."""
    if Path(path).is_symlink():
        raise store.Problem("symlink", "Select the original directory.")
    base = Path(path).resolve(strict=True)
    try:
        with directory(base) as fd:
            st = os.fstat(fd)
            if st.st_uid != os.getuid() or st.st_mode & 0o022:
                raise ValueError("unsafe_root")
            spec, sha = manifest(fd)
            overrides = {
                k: v
                for k, v in {"denominator": denominator, "decimals": decimals}.items()
                if v is not None
            }
            grant = dict(
                overrides=overrides,
                root=str(base),
                identity=[st.st_dev, st.st_ino],
                sha=sha,
                export=allow_export,
            )
    except (OSError, ValueError, RecursionError) as exc:
        raise store.Problem(
            "invalid_selection",
            "Choose an owned, non-writable-by-others folder with a valid delivery.json.",
        ) from exc
    store.private_folder(store.root())
    store.private_folder(grants())
    token = secrets.token_hex(16)
    with open(grants() / token, "x", opener=lambda p, f: os.open(p, f, 0o600)) as f:
        json.dump(grant, f)
    return {
        "selection": token,
        "can_export": allow_export,
        "source": spec.source,
        "required": spec.allowed_and_required,
        "destination": spec.archive_name,
    }


def token_path(token):
    if not re.fullmatch(r"[a-f0-9]{32}", token):
        raise store.Problem("selection_required", "Supply a local selection ID, never a path.")
    return grants() / token


def revoke(token):
    token_path(token).unlink()
    return {"status": "revoked"}


def audit(data, spec, expected):
    try:
        if len(data) > spec.size_limit_bytes:
            raise ValueError("archive_size")
        contents = entries(data, spec.size_limit_bytes)
        names = set(contents)
        required = set(spec.allowed_and_required)
        forbidden = sorted(n for n in names if Path(n).suffix.lower() in spec.forbidden)
        issues = dict(
            missing=sorted(required - names),
            unexpected=sorted(names - required),
            forbidden=forbidden,
            changed=sorted(n for n in names & required if expected.get(n) != contents[n]),
        )
        ok = not any(issues.values())
        return result(
            OK if ok else FAIL,
            "archive" if ok else "contents_mismatch",
            "inspected_zip",
            spec.archive_name,
            "ZIP member names, sizes and payloads only",
            sorted(required),
            {k: len(v) for k, v in contents.items()},
            "" if ok else "Rebuild from the approved selection.",
            issues=issues,
            bytes=len(data),
            sha256=checksum(data),
        )
    except ValueError as exc:
        return result(
            FAIL,
            "invalid_archive",
            "inspected_zip",
            spec.archive_name,
            "Archive structure only",
            hint="Reject the unsafe or oversized archive.",
            issue=str(exc)[:60],
        )


def publish(fd, spec, files):
    """Reopen and audit a private temporary file, then create the final name atomically."""
    out = BytesIO()
    with ZipFile(out, "w", compression=ZIP_STORED) as z:
        for name, payload in files.items():
            z.writestr(name, payload)
    if out.tell() > spec.size_limit_bytes:
        raise ValueError("archive_size")
    temp = ".doonce-" + secrets.token_hex(12)
    handle = os.open(temp, os.O_EXCL | os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600, dir_fd=fd)
    try:
        with os.fdopen(handle, "wb") as f:
            f.write(out.getbuffer())
            f.flush()
            os.fsync(f.fileno())
        rawfd = os.open(temp, os.O_RDONLY | os.O_NOFOLLOW, dir_fd=fd)
        with os.fdopen(rawfd, "rb") as file:
            receipt = audit(file.read(spec.size_limit_bytes + 1), spec, files)
        if receipt["status"] != OK:
            return receipt
        os.link(temp, spec.archive_name, src_dir_fd=fd, dst_dir_fd=fd, follow_symlinks=False)
    finally:
        os.unlink(temp, dir_fd=fd)
    # Inspect the delivered path as well as the staged archive.
    return audit(selected(fd, spec.archive_name, spec.size_limit_bytes), spec, files)


def evaluate(fd, spec, grant, active, mode, approval):
    source = selected(fd, spec.source, 1_000_000)
    slides = selected(fd, spec.slide, spec.size_limit_bytes)
    versions = {
        k: active[k]["revision"]
        for k in ("report.precision", "report.definition", "pack.working")
        if k in active
    }
    denominator = active.get("report.definition", {}).get("value", spec.denominator)
    decimals = int(active.get("report.precision", {}).get("value", spec.percentage_decimals))
    override = grant.get("overrides", {})
    denominator = override.get("denominator", denominator)
    decimals = override.get("decimals", decimals)
    # Keep all versions in the preview digest. Attribute the calculation only
    # to rules that actually supplied its denominator or precision.
    applied = {
        key: versions[key]
        for key, field in (("report.definition", "denominator"), ("report.precision", "decimals"))
        if key in versions and field not in override
    }
    check = campaign.verify(
        source, slides, spec.client, spec.period, denominator, decimals, applied
    )
    check["overrides"] = override
    if mode == "conversion":
        return check
    files = {spec.slide: slides}
    remaining = spec.size_limit_bytes - len(slides)
    for name in spec.allowed_and_required:
        if name != spec.slide:
            data = selected(fd, name, remaining)
            if not data.startswith(b"%PDF-") or b"%%EOF" not in data[-1024:]:
                raise ValueError("invalid_pdf_header")
            remaining -= len(data)
            files[name] = data
    footprint = {n: checksum(data) for n, data in files.items()}
    preview = store.digest(
        [grant["sha"], grant["identity"], override, versions, checksum(source), footprint, VERSION]
    )
    info = dict(
        included=list(files),
        omitted=[spec.source, "delivery.json"],
        conversion=check,
        sizes={n: len(data) for n, data in files.items()},
        can_export=grant["export"],
        exported=False,
    )
    if check["status"] != OK:
        return result(
            check["status"],
            "delivery_held",
            "inspected_files",
            spec.archive_name,
            SCOPE,
            check["expected"],
            check["actual"],
            check["hint"],
            **info,
        )
    if mode == "preview":
        # Exact stored ZIP size for the ASCII or UTF-8 member names written by this version.
        size = 22 + sum(76 + 2 * len(n.encode()) + len(payload) for n, payload in files.items())
        if size > spec.size_limit_bytes:
            raise ValueError("archive_size")
        return result(
            OK,
            "preview",
            "inspected_files",
            spec.archive_name,
            SCOPE,
            spec.allowed_and_required,
            list(files),
            preview_digest=preview,
            zip_bytes=size,
            **info,
        )
    if mode == "export":
        if not grant["export"]:
            raise store.Problem(
                "export_denied", "Only a locally selected export folder can receive a ZIP."
            )
        if not secrets.compare_digest(preview, approval):
            raise store.Problem(
                "stale_preview",
                "Preview again. An input, preference or validation version changed.",
            )
        receipt = publish(fd, spec, files)
        info["exported"] = receipt["status"] == OK
    elif mode == "audit":
        receipt = audit(selected(fd, spec.archive_name, spec.size_limit_bytes), spec, files)
    else:
        raise ValueError("invalid_mode")
    return dict(receipt, **info)


def inspect(token, mode="preview", approval=""):
    try:
        token_path(token)
        with directory(grants()) as registry:
            grant = json.loads(selected(registry, token, 8192))
        with directory(grant["root"]) as fd:
            st = os.fstat(fd)
            if (
                grant["identity"] != [st.st_dev, st.st_ino]
                or st.st_mode & 0o022
                or st.st_uid != os.getuid()
            ):
                raise ValueError("directory_changed")
            spec, sha = manifest(fd)
            if grant["sha"] != sha:
                raise ValueError("manifest_changed")
            # Keep preference writers out until the export has used that exact snapshot.
            with store.connection(write=mode == "export") as db:
                active = {k: r for k, r in store.rows(db).items() if not r["paused"]}
                return evaluate(fd, spec, grant, active, mode, approval)
    except store.Problem as exc:
        if exc.code.startswith("store_"):
            raise
        return missing(exc.code, exc.hint)
    except FileExistsError:
        return result(
            FAIL,
            "destination_exists",
            "local_folder",
            "export",
            SCOPE,
            hint="Choose a new delivery destination. Nothing overwritten.",
        )
    except FileNotFoundError:
        return missing(
            "missing_file", "Check the selection ID, required files and local availability."
        )
    except OSError:
        return missing("access_denied", "Check file access, symlinks and free space.")
    except (ValueError, ValidationError, RecursionError, KeyError, TypeError) as exc:
        code = str(exc) if re.fullmatch(r"[a-z_]{1,40}", str(exc)) else "invalid_selection"
        return result(
            FAIL,
            code,
            "local_folder",
            "selection",
            SCOPE,
            hint="Check the manifest, names, file types and size cap.",
        )
