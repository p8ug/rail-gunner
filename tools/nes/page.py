#!/usr/bin/env python3
"""A picture of the NES version after some frames and some buttons.

    python3 tools/nes/page.py OUT.png [--frames N] [--press FRAME:PAD,...]
                              [--poke FRAME:NAME:VALUE,...] [--image FILE.nes]
                              [--save FILE]

--press: the buttons held from a frame on, as nes.pad() gives them (hex: 80
A, 40 B, 20 Select, 10 Start, 08 up, 04 down, 02 left, 01 right).  --poke: a
variable of the program by its name, a byte.  The title page waits from
frame 60 on.  Also says how many writes to the PPU came after the vertical
blank's end with the picture on.
"""
import argparse
import subprocess
from pathlib import Path

from nth import NTH, ROOT, picture, read_symbols

IMAGE = ROOT / "build" / "nes" / "rail_gunner.nes"


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("shot")
    parser.add_argument("--image", default=str(IMAGE))
    parser.add_argument("--frames", type=int, default=120)
    parser.add_argument("--press", default="")
    parser.add_argument("--poke", default="")
    parser.add_argument("--save", help="the file that is the cartridge's battery")
    args = parser.parse_args()
    image = Path(args.image)
    out = image.parent
    symbols, _ = read_symbols(image)
    steps = []
    for part in filter(None, args.press.split(",")):
        frame, pad = part.split(":")
        steps.append((int(frame), "pad %s" % pad))
    for part in filter(None, args.poke.split(",")):
        frame, name, value = part.split(":")
        steps.append((int(frame), "poke %x %x" % (symbols[name], int(value, 0))))
    steps.sort(key=lambda step: step[0])
    (out / "page.script").write_text("".join("%d %s\n" % step for step in steps))
    subprocess.run([str(NTH), str(image), "--script", str(out / "page.script"), "--frames", str(args.frames),
                    "--log", str(out / "page.log"), "--dump", str(out / "page.dump")]
                   + (["--save", args.save] if args.save else []), check=True)
    log = [[int(v) for v in line.split()] for line in open(out / "page.log")]
    print("writes after the blank's end: %d" % sum(row[5] for row in log))
    picture((out / "page.dump").read_bytes(), args.shot)


if __name__ == "__main__":
    main()
