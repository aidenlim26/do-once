"""Offline kit bootstrap for the local demo and management CLI."""

import sys
from pathlib import Path

base = Path(__file__).resolve().parent
sys.path[:0] = [str(base / "server"), str(base / "server/lib"), str(base)]

if sys.argv[1:2] in (["demo"], ["smoke"]):
    from scripts.demo import main

    main()
elif sys.argv[1:2] == ["benchmark"]:
    from scripts.benchmark import main

    main()
elif sys.argv[1:2] == ["catalog"]:
    from catalog import create

    if len(sys.argv) != 3:
        raise SystemExit("Supply a new directory for the local catalog.")
    create(next(base.glob("*-ChatGPT.zip")), sys.argv[2])
elif sys.argv[1:2] == ["fixtures"]:
    from scripts.fixtures import build

    if len(sys.argv) != 3:
        raise SystemExit("Supply a new local directory for synthetic files.")
    print(build(sys.argv[2]))
else:
    from doonce.cli import main

    main()
