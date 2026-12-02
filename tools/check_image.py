#!/usr/bin/env python3
"""Is a built image the cartridge it should be?  What can be said without an emulator.

    python3 tools/check_image.py build/nes/rail_gunner.nes
    python3 tools/check_image.py build/snes/rail_gunner.sfc
    python3 tools/check_image.py build/genesis/rail_gunner.gen

.nes: the iNES header says MMC1, 256 KB of program, no picture ROM and a
battery, the file is that long, and the reset vector is in the last bank.
.sfc: the file is 32 KB or 256 KB, the header in the ROM says LoROM, fast,
with RAM and a battery, names the cartridge RAIL GUNNER, its checksum is
the file's, and the reset vector is in the ROM.
.gen: the file is a power of two long, the header says SEGA, names the
cartridge RAIL GUNNER, has RAM with a battery, and its checksum is the
file's.  It prints a line and fails when one of these is not so.
"""
import sys
from pathlib import Path


def nes(data):
    wrong = []
    if data[:4] != b"NES\x1a":
        return ["no iNES header"]
    mapper = (data[6] >> 4) | (data[7] & 0xf0)
    if mapper != 1:
        wrong.append("mapper %d, not the MMC1" % mapper)
    if data[4] != 16 or data[5] != 0:
        wrong.append("%d banks of program and %d of pictures, not 16 and 0" % (data[4], data[5]))
    if not data[6] & 2:
        wrong.append("no battery")
    if len(data) != 16 + data[4] * 16384:
        wrong.append("the file is %d bytes" % len(data))
    reset = int.from_bytes(data[-4:-2], "little")
    if reset < 0xc000:
        wrong.append("the reset vector is $%04x, not in the last bank" % reset)
    return wrong


def snes(data):
    wrong = []
    if len(data) not in (32768, 262144):
        return ["the file is %d bytes" % len(data)]
    header = data[0x7fc0:0x8000]
    if header[0x15] != 0x30:
        wrong.append("the header's mode is $%02x, not a fast LoROM" % header[0x15])
    if header[0x16] != 2 or header[0x18] != 1:
        wrong.append("the header says no RAM with a battery (the snessave module)")
    if 1024 << header[0x17] != len(data):
        wrong.append("the header says %d KB" % (1 << header[0x17]))
    check = int.from_bytes(header[0x1e:0x20], "little")
    complement = int.from_bytes(header[0x1c:0x1e], "little")
    if check ^ complement != 0xffff or sum(data) & 0xffff != check:
        wrong.append("the header's checksum is not the file's")
    if header[:21].decode("ascii", "replace").rstrip() != "RAIL GUNNER":
        wrong.append("the cartridge's name is '%s'" % header[:21].decode("ascii", "replace").rstrip())
    reset = int.from_bytes(header[0x3c:0x3e], "little")
    if reset < 0x8000:
        wrong.append("the reset vector is $%04x, not in the ROM" % reset)
    return wrong


def genesis(data):
    wrong = []
    if len(data) < 131072 or len(data) & (len(data) - 1):
        return ["the file is %d bytes" % len(data)]
    if data[0x100:0x104] != b"SEGA":
        return ["no SEGA at $100"]
    for at in (0x120, 0x150):
        name = data[at:at + 48].decode("ascii", "replace").rstrip()
        if name != "RAIL GUNNER":
            wrong.append("the cartridge's name at $%x is '%s'" % (at, name))
    if data[0x1b0:0x1b2] != b"RA":
        wrong.append("the header says no RAM with a battery (the genesissave module)")
    words = sum(int.from_bytes(data[at:at + 2], "big") for at in range(0x200, len(data), 2)) & 0xffff
    if words != int.from_bytes(data[0x18e:0x190], "big"):
        wrong.append("the header's checksum is not the file's")
    return wrong


def main():
    path = Path(sys.argv[1])
    data = path.read_bytes()
    wrong = {".nes": nes, ".sfc": snes, ".gen": genesis}[path.suffix](data)
    if wrong:
        sys.exit("%s: %s" % (path, "; ".join(wrong)))
    print("%s: %d KB, the cartridge's header is as it should be" % (path, len(data) // 1024))


if __name__ == "__main__":
    main()
