#!/usr/bin/env python3
"""Does this p8c have what the NES or the SNES version needs?

    python3 tools/check_library.py nes|snes [p8c and its arguments]

The NES version uses nes.on_vblank and nes.save, the SNES version the snes
target with snes.map_changed, snes.font and the snessave module: all of
them p8p8 has after 0.7.1.  The version's number does not say (a build
between releases has the old one), so this looks in the library that p8c
names, or that its -lib argument does.  It fails with a line that says what
is missing; `make nes` and `make snes` run it first, and CI asks it whether
the two can be built at all.
"""
import re
import subprocess
import sys
from pathlib import Path

NEEDS = {
    "nes": [("nes/syslib.p8", "on_vblank"), ("nes/syslib.p8", "save = $7f00"), ("nesmmc1/target.properties", "")],
    "snes": [("snes/syslib.p8", "map_changed"), ("snes/syslib.p8", "sub font"), ("snes/snessave.p8", "")],
}


def library(command):
    if "-lib" in command:
        return Path(command[command.index("-lib") + 1])
    said = subprocess.run(command + ["-version"], capture_output=True, text=True).stdout
    found = re.search(r"^library: (.+)$", said, re.MULTILINE)
    return Path(found.group(1).strip()) if found else None


def main():
    machine = sys.argv[1]
    command = sys.argv[2:] or ["p8c"]
    where = library(command)
    missing = []
    for name, text in NEEDS[machine]:
        file = where / "targets" / name if where else None
        if not file or not file.exists() or text not in file.read_text():
            missing.append(text or name)
    if missing:
        sys.exit("the %s version needs a newer p8p8 than `%s`: its library has no %s" % (
            machine.upper(), " ".join(command), ", ".join(missing)))


if __name__ == "__main__":
    main()
