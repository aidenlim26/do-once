"""Results name the exact claim and evidence boundary. No implicit file verification."""

from hashlib import sha256

OK = "verified"
FAIL = "failed"
UNKNOWN = "unable_to_verify"
VERSION = "1.0"


def checksum(data):
    return sha256(data).hexdigest()


def result(status, code, basis, location, coverage, expected=None, actual=None, hint="", **details):
    assert status in (OK, FAIL, UNKNOWN)
    return dict(
        status=status,
        code=code,
        basis=basis,
        location=location,
        coverage=coverage,
        expected=expected,
        actual=actual,
        hint=hint,
        checker=VERSION,
        **details,
    )


def missing(
    code, hint, location="input", basis="unavailable", coverage="No claim verified", **details
):
    return result(UNKNOWN, code, basis, location, coverage, hint=hint, **details)


def repair(receipt, attempt):
    """A request may describe the initial draft (0) or either of two repairs."""
    allowed = receipt["status"] == FAIL and 0 <= attempt < 2
    receipt.update(attempt=attempt, repair_requested=allowed)
    if receipt["status"] == FAIL and not allowed:
        receipt["hint"] = "Stop repairs. Report this discrepancy and leave delivery on hold."
    return receipt
