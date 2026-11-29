#!/usr/bin/env python3
"""Run the NES prototype in nth, the NES without a window, and say what it cost.

    python3 tools/nes/nth.py [--pad HEX] [--frames N] [--shot FILE.png] [--routines]

--pad is what is held on the controller when the program starts (the scene:
see proto/nes/arena.p8).  The numbers are for the frames after the tenth
tick.  --shot writes the picture at the end, --routines lists the cycles of
every routine.
"""
import argparse
import bisect
import collections
import re
import struct
import subprocess
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IMAGE = ROOT / "build" / "nes" / "arena.nes"
NTH = ROOT / "build" / "nth"
FRAME = 29780.5
BLANK = 2273

PALETTE = bytes.fromhex(
    "666666002A881412A73B00A45C007E6E00406C0600561D003335000B4800005200004F0800404D000000000000000000"
    "ADADAD155FD94240FF7527FEA01ACCB71E7BB53120994E006B6D003887000C9300008F32007C8D000000000000000000"
    "FFFEFF64B0FF9290FFC676FFF36AFFFE6ECCFE8170EA9E22BCBE0088D8005CE43045E08248CDDE4F4F4F000000000000"
    "FFFEFFC0DFFFD3D2FFE8C8FFFBC2FFFEC4EAFECCC5F7D8A5E4E594CFEF96BDF4ABB3F3CCB5EBF2B8B8B8000000000000")


def read_symbols(image):
    """The addresses of variables and routines as block.name, and the routines' labels in order."""
    stem = image.with_suffix("")
    symbols, labels = {}, []
    for line in open(str(stem) + ".asm"):
        found = re.match(r"p8b_(\w+)\.p8v_(\w+) = (\d+)$", line.strip())
        if found:
            symbols[found.group(1) + "." + found.group(2)] = int(found.group(3))
    for line in open(str(stem) + ".vice-mon-list"):
        found = re.match(r"al ([0-9a-f]+) \.(\S+)", line)
        if not found:
            continue
        address, parts = int(found.group(1), 16), found.group(2).split(":")
        block = parts[0][4:] if parts[0].startswith("p8b_") else parts[0]
        if len(parts) == 2:
            name = re.sub(r"^p8[vsl]_", "", parts[1])
            symbols.setdefault(block + "." + name, address)
            if address >= 0x8000 and not parts[1].startswith("p8v_"):
                labels.append((address, block + "." + name))
    labels.sort()
    return symbols, labels


def picture(dump, path):
    vram, colours, oam, ctrl = dump[:0x4000], dump[0x4000:0x4020], dump[0x4020:0x4120], dump[0x4120]
    back = 0x1000 if ctrl & 0x10 else 0
    front = 0x1000 if ctrl & 0x08 else 0
    pixels = bytearray(256 * 240)

    def tile(table, number, row):
        low, high = vram[table + number * 16 + row], vram[table + number * 16 + row + 8]
        return [((low >> (7 - x)) & 1) | (((high >> (7 - x)) & 1) << 1) for x in range(8)]

    for ty in range(30):
        for tx in range(32):
            attribute = vram[0x23c0 + (ty // 4) * 8 + tx // 4]
            group = (attribute >> (((ty & 2) << 1) | (tx & 2))) & 3
            for row in range(8):
                for x, value in enumerate(tile(back, vram[0x2000 + ty * 32 + tx], row)):
                    pixels[(ty * 8 + row) * 256 + tx * 8 + x] = colours[group * 4 + value] if value else colours[0]
    for n in range(63, -1, -1):
        y, number, attributes, x0 = oam[n * 4:n * 4 + 4]
        if y >= 239:
            continue
        for row in range(8):
            values = tile(front, number, 7 - row if attributes & 0x80 else row)
            if attributes & 0x40:
                values.reverse()
            for x, value in enumerate(values):
                if value and x0 + x < 256 and y + 1 + row < 240:
                    pixels[(y + 1 + row) * 256 + x0 + x] = colours[16 + (attributes & 3) * 4 + value]
    rows = bytearray()
    for y in range(480):
        rows.append(0)
        for x in range(256):
            rows += PALETTE[pixels[(y // 2) * 256 + x] * 3:pixels[(y // 2) * 256 + x] * 3 + 3] * 2

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    with open(path, "wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 512, 480, 8, 2, 0, 0, 0))
                  + chunk(b"IDAT", zlib.compress(bytes(rows))) + chunk(b"IEND", b""))


def spread(values):
    values = sorted(values)
    return "mean %.0f, 90%% %d, 99%% %d, most %d" % (
        sum(values) / len(values), values[len(values) * 9 // 10], values[len(values) * 99 // 100], values[-1])


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--image", default=str(IMAGE))
    parser.add_argument("--pad", default="0")
    parser.add_argument("--frames", type=int, default=1500)
    parser.add_argument("--shot")
    parser.add_argument("--routines", action="store_true")
    args = parser.parse_args()
    image = Path(args.image)
    symbols, labels = read_symbols(image)
    wait = symbols["video.vsync"]
    watch = ["main.ticks", "video.streamUsed", "video.starved"]
    out = image.parent
    command = [str(NTH), str(image), "--pad", args.pad, "--idle", "%x-%x" % (wait, wait + 16),
               "--watch", ",".join("%x" % symbols[name] for name in watch), "--log", str(out / "nth.log")]

    def rows():
        return [[int(v) for v in line.split()] for line in open(out / "nth.log")]

    subprocess.run(command + ["--frames", "400"], check=True)
    first = next(row[0] for row in rows() if row[6] >= 10)
    subprocess.run(command + ["--frames", str(first + args.frames), "--from", str(first),
                              "--profile", str(out / "nth.profile"), "--dump", str(out / "nth.dump")], check=True)
    log = [row for row in rows() if row[0] >= first]
    changes = sum(1 for a, b in zip(log, log[1:]) if a[6] != b[6])
    print("pad %s: %d frames, %d ticks: %.1f%% of full speed" % (args.pad, len(log), changes, 100 * changes / (len(log) - 1)))
    print("  the program's cycles in a frame (of %d): %s" % (FRAME, spread([row[1] for row in log])))
    print("  the vertical blank's routine: %s" % spread([row[2] for row in log]))
    print("  bytes to the PPU in a frame: %s" % spread([row[3] for row in log]))
    print("  the last write to the PPU, cycles after the blank began (it ends at %d): %s" % (BLANK, spread([row[4] for row in log])))
    print("  writes after the blank's end: %d" % sum(row[5] for row in log))
    print("  the list's bytes: %s" % spread([row[7] for row in log]))
    print("  ticks that left cells for the next: %d" % sum(1 for a, b in zip(log, log[1:]) if a[6] != b[6] and b[8]))

    cycles, calls = collections.Counter(), {}
    starts = [address for address, _ in labels]
    for line in open(out / "nth.profile"):
        address, spent, times = line.split()
        address, spent, times = int(address, 16), int(spent), int(times)
        at = bisect.bisect_right(starts, address) - 1
        name = labels[at][1] if at >= 0 else "?"
        cycles[name] += spent
        if at >= 0 and labels[at][0] == address:
            calls[name] = times
    video = sum(spent for name, spent in cycles.items() if name.startswith("video.") and name not in ("video.init", "video.vsync", "video.waitBlank"))
    print("  the video block: %.0f cycles a tick (%.1f%% of a frame)" % (video / changes, 100 * video / changes / FRAME))
    for name in ["video.cell", "video.background", "video.put", "video.mark", "video.sweep", "video.flush", "video.write", "video.spriteAt"]:
        if name in cycles:
            print("    %-18s %6.0f a tick, %5.1f calls a tick, %5.0f a call" % (
                name, cycles[name] / changes, calls.get(name, 0) / changes, cycles[name] / max(1, calls.get(name, 1))))
    if args.routines:
        total = sum(cycles.values())
        for name, spent in cycles.most_common(25):
            print("  %6.2f%%  %s" % (100 * spent / total, name))
    if args.shot:
        picture((out / "nth.dump").read_bytes(), args.shot)


if __name__ == "__main__":
    main()
