"""Bounded non-extracting ZIP intake for PPTX and delivery files."""

import stat
import struct
import zlib
from io import BytesIO
from time import monotonic
from zipfile import ZIP_DEFLATED, ZIP_STORED, BadZipFile, ZipFile

from .names import canonical, safe_relative

LIMIT = 20_000_000
EXPANDED = 32_000_000


class BadArchive(ValueError):
    pass


def entries(data, max_bytes=EXPANDED):
    """No ZIP64, comments, volumes, encrypted members, nested archives or special files."""
    try:
        if not 22 <= len(data) <= LIMIT or not data.startswith(b"PK\x03\x04"):
            raise BadArchive("archive_size_or_header")
        magic, disk, start, n, total, size, offset, comment = struct.unpack("<4s4H2LH", data[-22:])
        if (
            magic != b"PK\x05\x06"
            or disk
            or start
            or n != total
            or not 1 <= n <= 512
            or comment
            or offset + size != len(data) - 22
            or size > 262144
        ):
            raise BadArchive("central_directory")
        out = {}
        seen = set()
        used = 0
        started = monotonic()
        with ZipFile(BytesIO(data)) as archive:
            if len(archive.infolist()) != n:
                raise BadArchive("entry_count")
            for member in archive.infolist():
                name = member.filename
                mode = member.external_attr >> 16
                if (
                    member.orig_filename != name
                    or not (safe_relative(name) or name == "_rels/.rels")
                    or stat.S_IFMT(mode) not in (0, stat.S_IFREG)
                    or member.flag_bits & 1
                    or member.compress_type not in (ZIP_STORED, ZIP_DEFLATED)
                ):
                    raise BadArchive("unsafe_member")
                if canonical(name) in seen:
                    raise BadArchive("duplicate_member")
                seen.add(canonical(name))
                used += member.file_size
                if (
                    used > max_bytes
                    or member.file_size > 200 * max(1, member.compress_size)
                    or monotonic() - started > 3
                ):
                    raise BadArchive("expansion_limit")
                payload = archive.read(member)
                if len(payload) != member.file_size:
                    raise BadArchive("incomplete_member")
                if name.casefold().endswith((".zip", ".rar", ".7z", ".tar", ".gz", ".mcpb")) or (
                    payload.startswith(b"PK") and not name.lower().endswith(".pptx")
                ):
                    raise BadArchive("recursive_archive")
                out[name] = payload
        return out
    except (
        BadZipFile,
        RuntimeError,
        EOFError,
        NotImplementedError,
        UnicodeError,
        struct.error,
        zlib.error,
        OverflowError,
    ) as exc:
        raise BadArchive("invalid_zip") from exc
