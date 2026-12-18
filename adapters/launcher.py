"""Private import path, no user site packages, network bootstrap or shell."""

import sys
from pathlib import Path

here = Path(__file__).resolve().parent
sys.path[:0] = [str(here), str(here / "lib")]

from doonce.server import main  # noqa: E402

main()
