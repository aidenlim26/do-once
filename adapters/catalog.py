"""Build a local catalog in a new folder. Never edits an existing host configuration."""

import json
from pathlib import Path
from zipfile import ZipFile


def create(archive, folder):
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=False)
    target = folder / "plugins/doonce"
    with ZipFile(archive) as z:
        if any(Path(p).is_absolute() or ".." in Path(p).parts for p in z.namelist()):
            raise ValueError("Unsafe package")
        z.extractall(target)
    plugin = json.loads((target / "plugin.json").read_text())
    if plugin["name"] != "doonce":
        raise ValueError("Wrong package")
    config = {
        "name": "doonce-local",
        "plugins": [
            {
                "name": "doonce",
                "source": {"source": "local", "path": "./plugins/doonce"},
                "policy": {"installation": "AVAILABLE", "authentication": "ON_INSTALL"},
                "category": "Productivity",
            }
        ],
    }
    file = folder / ".agents/plugins/marketplace.json"
    file.parent.mkdir(parents=True)
    file.write_text(json.dumps(config, indent=2) + "\n")
    print("Local catalog prepared in", folder.resolve())
    print("No desktop settings changed. See docs/install.md.")
