#!/usr/bin/env python3
"""Does this p8c have what the NES version needs?

    python3 tools/nes/check_library.py [p8c]

The NES version uses nes.on_vblank and nes.save, which p8p8 has after 0.7.1.
The version's number does not say (a build between releases has the old
one), so this looks in the library that p8c names.
"""
import re
import subprocess
import sys
from pathlib import Path


def main():
    compiler = sys.argv[1] if len(sys.argv) > 1 else "p8c"
    said = subprocess.run([compiler, "-version"], capture_output=True, text=True).stdout
    found = re.search(r"^library: (.+)$", said, re.MULTILINE)
    library = Path(found.group(1).strip()) / "targets" / "nes" / "syslib.p8" if found else None
    text = library.read_text() if library and library.exists() else ""
    missing = [name for name in ("on_vblank", "save = $7f00") if name not in text]
    if missing:
        sys.exit("make nes: the NES library of %s has no nes.on_vblank or no nes.save: a newer p8p8 is needed" % compiler)


if __name__ == "__main__":
    main()
