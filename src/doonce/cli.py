"""Only local users can stage files. Management commands never confer file access."""

import argparse
import json
import os
import secrets
import sys

from . import pack, preferences, store
from .checks import names


def manage(args):
    if args.command in ("activity", "probe"):
        from . import activity, probe

        if args.output.exists():
            raise store.Problem("output_exists", "Choose a new HTML file.")
        if args.command == "activity":
            if args.capture:
                return activity.write(args.output, probe.capture(), "Timed local MCP capture")
            return activity.write(args.output)
        print(
            "For up to 10 minutes, connected 0.2.0 servers sharing this store will use "
            "only test data for recall and draft checks. Other MCP calls will be blocked. "
            "Close unrelated chats. Press Ctrl-C to stop."
        )
        info = probe.run()
        report = activity.write(args.output, info, "Manual answers · isolated test")
        report["rounds"] = info["rounds"]
        return report
    if args.command == "trace":
        from .diagnostics import configure

        return configure(args.mode)
    if args.command == "feedback":
        from .learning import feedback

        return feedback(args.key, args.revision, args.label, args.phrase, args.request_id)
    if args.command == "stage":
        return pack.stage(args.directory, args.allow_export, args.denominator, args.decimals)
    if args.command == "revoke":
        return pack.revoke(args.selection)
    if args.command in ("preview", "audit", "conversion", "zip"):
        return pack.inspect(
            args.selection,
            "export" if args.command == "zip" else args.command,
            getattr(args, "digest", ""),
        )
    if args.command == "names":
        current = store.active()
        return names.preview(
            args.files,
            args.date or current.get("file.date", {}).get("value"),
            args.separator or current.get("file.separator", {}).get("value"),
        )
    if args.command == "set":
        expected = json.loads(args.expected)
        if not isinstance(expected, dict) or not all(
            type(v) is int and v >= 0 for v in expected.values()
        ):
            raise ValueError
        return preferences.update(args.statement, secrets.token_hex(16), expected, "cli")
    if args.command in ("pause", "resume", "forget", "undo"):
        return store.mutate(
            {args.key: None}, {args.key: args.revision}, secrets.token_hex(16), "cli", args.command
        )
    ident, current = store.read()
    if args.command == "doctor":
        from importlib.metadata import version

        return {
            "installation": ident,
            "store": str(store.root()),
            "python": sys.version.split()[0],
            "mcp": version("mcp"),
            "schema": 1,
            "rules": len(current),
        }
    if args.command == "recall":
        return preferences.recall(args.task, current, topics=args.topic)
    if args.command == "explain":
        if args.key not in current:
            raise store.Problem("unknown_rule", "Run list to inspect current keys.")
        return preferences.summary(current[args.key], True)
    rules = [preferences.summary(r, True) for r in current.values()]
    if args.command == "export":
        payload = json.dumps({"version": 1, "preferences": rules}, indent=2)
        with open(args.file, "x", opener=lambda path, flags: os.open(path, flags, 0o600)) as f:
            f.write(payload + "\n")
        return {"status": "exported", "count": len(rules)}
    return rules


def main():
    from pathlib import Path

    parser = argparse.ArgumentParser(prog="doonce")
    sub = parser.add_subparsers(dest="command", required=True)
    for name in ("list", "doctor"):
        sub.add_parser(name)
    sub.add_parser("explain").add_argument("key")
    sub.add_parser("export").add_argument("file", type=Path)
    p = sub.add_parser("recall")
    p.add_argument("task")
    p.add_argument("--topic", action="append", default=[])
    p = sub.add_parser("set")
    p.add_argument("statement")
    p.add_argument("--expected", default="{}")
    for action in ("pause", "resume", "undo", "forget"):
        p = sub.add_parser(action)
        p.add_argument("key")
        p.add_argument("revision", type=int)
    p = sub.add_parser("feedback")
    p.add_argument("key")
    p.add_argument("revision", type=int)
    p.add_argument("label", choices=["relevant", "irrelevant", "correction", "rejected"])
    p.add_argument("phrase")
    p.add_argument("request_id")
    sub.add_parser("probe").add_argument("output", type=Path)
    p = sub.add_parser("activity")
    p.add_argument("output", type=Path)
    p.add_argument(
        "--capture", action="store_true", help="Capture only this session for up to 10 minutes"
    )
    sub.add_parser("trace").add_argument("mode", choices=["on", "off", "status"])
    p = sub.add_parser("stage")
    p.add_argument("directory", type=Path)
    p.add_argument("--allow-export", action="store_true")
    p.add_argument("--denominator", choices=["visits", "unique_visitors"])
    p.add_argument("--decimals", type=int, choices=range(5))
    for mode in ("preview", "audit", "conversion", "zip", "revoke"):
        p = sub.add_parser(mode)
        p.add_argument("selection")
        if mode == "zip":
            p.add_argument("digest")
    p = sub.add_parser("names")
    p.add_argument("files", nargs="+")
    p.add_argument("--date", choices=["iso", "written"])
    p.add_argument("--separator", choices=["hyphen", "underscore"])
    args = parser.parse_args()
    try:
        result = manage(args)
    except KeyboardInterrupt:
        parser.exit(130, "Cancelled.\n")
    except store.Problem as exc:
        result = exc.result()
    except (OSError, ValueError, TypeError) as exc:
        result = {
            "status": "error",
            "code": type(exc).__name__,
            "hint": "Check input format, destination and permissions.",
        }
    print(json.dumps(result, indent=2))
    if isinstance(result, dict) and result.get("status") in {
        "error",
        "conflict",
        "rejected",
        "failed",
        "unable_to_verify",
    }:
        sys.exit(1)


if __name__ == "__main__":
    main()
