#!/usr/bin/env python3
"""Drive the C64 test version of Rail Gunner in VICE (x64sc) and measure it.

    python3 tools/c64/c64.py speed [--wave 20] [--mode 3] [--seconds 30] [--pal]
    python3 tools/c64/c64.py peek game.wave video.ticks ...
    python3 tools/c64/c64.py shot FILE.png [--wave 20] [--seconds 10]
    python3 tools/c64/c64.py profile [--wave 20] [--mode 3] [--seconds 20] [--top 40] [LABEL ...]

VICE runs in warp mode, with its window, and is driven through its binary
monitor: the program's variables are read and written by name (from
build/c64/rail_gunner.vice-mon-list), and the joystick is held through
input.forced (src/c64/input_platform.p8).  speed starts a game at a wave in
a mode, holds fire and steers about, and counts the game's ticks
(video.ticks) against the frames (video.frames, counted by a raster
interrupt): full speed is a tick a frame.  The C64's frame is 50 a second
(PAL) or 60 (NTSC, the default: --pal for PAL), the game's tick was made for 60.  profile runs VICE's
own profiler (its text monitor's prof) over a while of play, with the
program's labels, and prints where the time went by routine.
"""
import argparse
import os
import re
import socket
import struct
import subprocess
import sys
import time
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PRG = ROOT / "build" / "c64" / "rail_gunner.prg"
PORT = 6502
TEXT_PORT = 6510                        # the text monitor's, for its profiler

UP, DOWN, LEFT, RIGHT, FIRE, START, SELECT = 1, 2, 4, 8, 16, 32, 64
# VICE's colours (its "pepto" palette)
PALETTE = [(0, 0, 0), (255, 255, 255), (104, 55, 43), (112, 164, 178), (111, 61, 134), (88, 141, 67),
           (53, 40, 121), (184, 199, 111), (111, 79, 37), (67, 57, 0), (154, 103, 89), (68, 68, 68),
           (108, 108, 108), (154, 210, 132), (108, 94, 181), (149, 149, 149)]
STEERING = [FIRE | LEFT, FIRE, FIRE | RIGHT, FIRE | RIGHT, FIRE, FIRE | LEFT]


def symbols():
    found = {}
    for line in open(PRG.with_suffix(".vice-mon-list")):
        m = re.match(r"al ([0-9a-f]+) \.p8b_(\w+):p8v_(\w+)$", line)
        if m:
            found[m.group(2) + "." + m.group(3)] = int(m.group(1), 16)
    return found


class Vice:
    def __init__(self, ntsc=False, port=PORT):
        self.symbols = symbols()
        self.request = 0
        args = ["x64sc", "-default", "-warp", "-sounddev", "dummy", "-binarymonitor",
                "-binarymonitoraddress", "ip4://127.0.0.1:%d" % port,
                "-remotemonitor", "-remotemonitoraddress", "ip4://127.0.0.1:%d" % TEXT_PORT,
                "-autostartprgmode", "1", "+autostart-delay-random"]
        if ntsc:
            args.append("-ntsc")
        args += ["-autostart", str(PRG)]
        self.process = subprocess.Popen(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(100):
            try:
                self.sock = socket.create_connection(("127.0.0.1", port))
                break
            except OSError:
                time.sleep(0.1)
        else:
            raise SystemExit("VICE's binary monitor does not answer")

    def text(self, line, wait=1.0):
        """A command of the text monitor; returns what it printed.  The machine
        stops while the monitor is used; go() lets it run again."""
        if not hasattr(self, "textsock"):
            for _ in range(50):
                try:
                    self.textsock = socket.create_connection(("127.0.0.1", TEXT_PORT))
                    break
                except OSError:
                    time.sleep(0.1)
            else:
                raise SystemExit("VICE's text monitor does not answer")
        self.textsock.settimeout(wait)
        self.textsock.sendall((line + "\n").encode())
        out = b""
        try:
            while True:
                more = self.textsock.recv(65536)
                if not more:
                    break
                out += more
        except socket.timeout:
            pass
        return out.decode(errors="replace")

    def close(self):
        try:
            self.command(0xbb)          # quit
        except OSError:
            pass
        try:
            self.process.wait(5)
        except subprocess.TimeoutExpired:
            self.process.kill()

    def receive(self, count):
        data = b""
        while len(data) < count:
            more = self.sock.recv(count - len(data))
            if not more:
                raise OSError("VICE closed the monitor")
            data += more
        return data

    def command(self, code, body=b""):
        """Send a command and return its response's body.  The machine stops
        while the monitor is used; go() lets it run again."""
        self.request += 1
        self.sock.sendall(struct.pack("<BBIIB", 2, 2, len(body), self.request, code) + body)
        while True:
            head = self.receive(12)
            _, _, length, kind, error, request = struct.unpack("<BBIBBI", head)
            answer = self.receive(length)
            if request == self.request:
                if error:
                    raise OSError("VICE's monitor: error %d for command %#x" % (error, code))
                return answer

    def go(self):
        self.command(0xaa)

    def read(self, address, count):
        body = struct.pack("<BHHBH", 0, address, address + count - 1, 0, 0)
        answer = self.command(0x01, body)
        return answer[2:2 + count]

    def write(self, address, data):
        body = struct.pack("<BHHBH", 0, address, address + len(data) - 1, 0, 0) + bytes(data)
        self.command(0x02, body)

    def peek(self, name, size=1):
        return int.from_bytes(self.read(self.symbols[name], size), "little")

    def poke(self, name, value, size=1):
        self.write(self.symbols[name], value.to_bytes(size, "little"))

    def run(self, seconds):
        """Let the machine run (in warp) for about this much of its own time."""
        start = self.peek("video.frames", 2)
        rate = 60 if self.ntsc else 50
        self.go()
        target = int(seconds * rate)
        while True:
            time.sleep(0.05)
            now = self.peek("video.frames", 2)
            if (now - start) & 0xffff >= target:
                return
            self.go()

    def hold(self, actions=None):
        self.poke("input.forced", 0 if actions is None else 0x80 | actions)

    def stat(self):
        return self.peek("video.ticks", 2), self.peek("video.frames", 2)

    def screenshot(self, path):
        """A PNG of the text screen (320 by 200), made from the screen at
        $c000, the colour RAM and the characters at $c800."""
        screen = self.read(0xc000, 1000)
        colours = self.read(0xd800, 1000)
        font = self.read(0xc800, 2048)
        rows = []
        for y in range(200):
            row = bytearray([0])
            for x in range(320):
                at = (y // 8) * 40 + x // 8
                bits = font[screen[at] * 8 + y % 8]
                lit = bits & (0x80 >> (x % 8))
                row += bytes(PALETTE[colours[at] & 15] if lit else PALETTE[0])
            rows.append(bytes(row))
        raw = zlib.compress(b"".join(rows))

        def chunk(kind, data):
            return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
        with open(path, "wb") as out:
            out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 320, 200, 8, 2, 0, 0, 0))
                      + chunk(b"IDAT", raw) + chunk(b"IEND", b""))


def start_game(vice, wave, mode):
    vice.run(3)                         # past the start, on the title page
    vice.poke("game.selectedWave", wave, 2)
    vice.poke("game.mode", mode)
    vice.poke("game.menuFocus", 0)
    vice.hold(FIRE)
    vice.run(0.2)
    vice.hold()
    vice.run(2)                         # past the wave's banner


def play(vice, seconds, step=3.0):
    """Hold fire and steer about.  Returns the game's ticks and the frames."""
    ticks0, frames0 = vice.stat()
    n = 0
    elapsed = 0.0
    while elapsed < seconds:
        vice.hold(STEERING[n % len(STEERING)])
        vice.run(step)
        elapsed += step
        n += 1
    vice.hold()
    ticks1, frames1 = vice.stat()
    return (ticks1 - ticks0) & 0xffff, (frames1 - frames0) & 0xffff


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("what", choices=["speed", "peek", "shot", "profile"])
    parser.add_argument("names", nargs="*")
    parser.add_argument("--wave", type=int, default=1)
    parser.add_argument("--mode", type=int, default=0, help="0 classic, 1 Conway Life, 2 HighLife, 3 rule 30, 4 rule 110")
    parser.add_argument("--seconds", type=float, default=30)
    parser.add_argument("--pal", action="store_true", help="a PAL C64 (the default is NTSC)")
    parser.add_argument("--top", type=int, default=40, help="profile: how many routines")
    args = parser.parse_args()
    vice = Vice(not args.pal)
    vice.ntsc = not args.pal
    try:
        if args.what == "peek":
            vice.run(args.seconds)
            for name in args.names:
                print(name, vice.peek(name, 2))
        elif args.what == "profile":
            # the game at its wave, a while of play, then the profiler for --seconds of play
            start_game(vice, args.wave, args.mode)
            play(vice, 3)
            vice.text('ll "%s"' % PRG.with_suffix(".vice-mon-list"), 3)
            vice.text("prof on")
            vice.text("x")
            ticks, frames = play(vice, args.seconds)
            print("%d ticks in %d frames" % (ticks, frames))
            vice.text("prof off")
            print(vice.text("prof flat %d" % args.top, 3))
            for name in args.names:
                print(vice.text("prof disass %s" % name, 3))
            vice.text("x")
        elif args.what == "shot":
            start_game(vice, args.wave, args.mode)
            play(vice, args.seconds)
            vice.screenshot(args.names[0])
        else:
            start_game(vice, args.wave, args.mode)
            ticks, frames = play(vice, args.seconds)
            rate = 60 if not args.pal else 50
            print("%d ticks in %d frames (%s): %.1f%% of a tick a frame, %.1f ticks a second (the game's full speed is 60)"
                  % (ticks, frames, "NTSC" if not args.pal else "PAL", 100 * ticks / max(1, frames), rate * ticks / max(1, frames)))
            print("wave", vice.peek("game.wave", 2), "ships", vice.peek("game.ships"))
    finally:
        vice.close()


if __name__ == "__main__":
    main()
