#!/usr/bin/env python3
"""Does this p8c have what the GameTank, the NES, the SNES, the MEGA65, the host or the Picocomputer version needs?

    python3 tools/check_library.py gametank|nes|snes|mega65|host|rp6502 [p8c and its arguments]

The NES version uses nes.on_vblank and nes.save, the SNES version the snes
target with snes.map_changed, snes.font and the snessave module: all of
them p8p8 has from 0.8.0 on.  The MEGA65 version needs mega65_tiles.seen(),
which shows 30 rows, and mega65_audio.release() (both from p8p8 0.10.0 on).
The GameTank version saves in two banks (191 and 254) and asks
gametank.save_bank() which one a sector is in (from p8p8 0.11.1 on).
The host version needs the host target, with host_tiles, host_input,
host_audio and host_save (p8p8 0.11.1 on).  The Picocomputer 6502 version
needs the rp6502 target, with rp6502_vga.font_glyph, rp6502_input and
rp6502_sound.psg_volume (p8p8 0.13.1 on).  A build between releases has the number of
the one before, so this looks in the library that p8c
names, or that its -lib argument does.  It fails with a line that says what
is missing; `make`, `make nes`, `make snes`, `make mega65`, `make host` and `make rp6502` run it first, and CI asks it whether
the two can be built at all.
"""
import re
import subprocess
import sys
from pathlib import Path

NEEDS = {
    "gametank": [("gametank/gametank_persist.p8", "sub save_bank")],
    "nes": [("nes/syslib.p8", "on_vblank"), ("nes/syslib.p8", "save = $7f00"), ("nesmmc1/target.properties", "")],
    "snes": [("snes/syslib.p8", "map_changed"), ("snes/syslib.p8", "sub font"), ("snes/snessave.p8", "")],
    "mega65": [("mega65/mega65_tiles.p8", "sub seen"), ("mega65/mega65_input.p8", ""), ("mega65/mega65_audio.p8", "sub release")],
    "host": [("host/target.properties", ""), ("host/host_tiles.p8", "sub visible"), ("host/host_input.p8", "sub key"),
             ("host/host_audio.p8", "sub voice_fine"), ("host/host_save.p8", "sub write")],
    "rp6502": [("rp6502/target.properties", ""), ("rp6502/rp6502_vga.p8", "sub font_glyph"),
               ("rp6502/rp6502_input.p8", "sub gamepads_on"), ("rp6502/rp6502_sound.p8", "sub psg_volume")],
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
