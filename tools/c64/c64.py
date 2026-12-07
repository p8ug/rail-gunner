#!/usr/bin/env python3
"""Drive the C64 version of Rail Gunner in VICE (x64sc) and measure it.

    python3 tools/c64/c64.py speed [--wave 20] [--mode 3] [--seconds 30] [--pal]
    python3 tools/c64/c64.py peek game.wave video.ticks ...
    python3 tools/c64/c64.py shot FILE.png [--wave 20] [--seconds 10]
    python3 tools/c64/c64.py profile [--wave 20] [--mode 3] [--seconds 20] [--top 40] [LABEL ...]
    python3 tools/c64/c64.py run [--seconds 30] [--wav FILE.wav]

Any command takes:
    --wav FILE      record the sound (VICE then runs in real time: it makes
                    no sound in warp mode)
    --disk FILE.d64 a disk in drive 8, for the high scores
    --sid 6581|8580 the older or the newer SID (VICE's default otherwise)
    --prg FILE      another build, with its .vice-mon-list beside it
    --c128          a C128 in C64 mode (x128 -go64), whose border runs at 2 MHz
    --console       no window (VICE's -console mode)
run plays the title page and, after 12 idle seconds, the demo, with its song.

VICE runs in warp mode, with its window, and is driven through its binary
monitor (on ports of its own, 16502 and 16510, so that another VICE is not
in the way): the program's variables are read and written by name (from the
.vice-mon-list beside the program), and the joystick is held through
input.forced (src/c64/input_platform.p8).  speed starts a game at a wave in
a mode, holds fire and steers about (and gives the ship its lives back, so
that the game goes on), and counts the game's ticks (video.ticks) against
the frames (video.frames, counted by a raster interrupt): full speed is a
tick a frame.  The C64's frame is 50 a second (PAL) or 60 (NTSC, the
default: --pal for PAL), the game's tick was made for 60.  profile runs
VICE's own profiler (its text monitor's prof) over a while of play, with
the program's labels, and prints where the time went by routine.

In zsh, pass the options as separate words: "--wave 20" in one variable is
one argument, which is taken as a name, and the game is played at wave 1.
"""
import argparse
import os
import re
import signal
import socket
import struct
import subprocess
import sys
import time
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PRG = ROOT / "build" / "c64" / "railgunner64.prg"
PORT = 16502                            # (not VICE's own 6502, which another VICE may have)
TEXT_PORT = 16510                       # the text monitor's, for its profiler

UP, DOWN, LEFT, RIGHT, FIRE, START, SELECT = 1, 2, 4, 8, 16, 32, 64
# VICE's colours (its "pepto" palette)
PALETTE = [(0, 0, 0), (255, 255, 255), (104, 55, 43), (112, 164, 178), (111, 61, 134), (88, 141, 67),
           (53, 40, 121), (184, 199, 111), (111, 79, 37), (67, 57, 0), (154, 103, 89), (68, 68, 68),
           (108, 108, 108), (154, 210, 132), (108, 94, 181), (149, 149, 149)]
STEERING = [FIRE | LEFT, FIRE, FIRE | RIGHT, FIRE | RIGHT, FIRE, FIRE | LEFT]


def symbols(prg=PRG):
    """The program's variables by name, from the labels beside it."""
    found = {}
    for line in open(Path(prg).with_suffix(".vice-mon-list")):
        m = re.match(r"al ([0-9a-f]+) \.p8b_(\w+):p8v_(\w+)$", line)
        if m:
            found[m.group(2) + "." + m.group(3)] = int(m.group(1), 16)
    return found


class Vice:
    def __init__(self, ntsc=False, port=PORT, wav=None, disk=None, prg=PRG, sid=None, c128=False, wait=True,
                 console=False):
        self.symbols = symbols(prg)
        self.wav = wav
        self.request = 0
        args = ["x128" if c128 else "x64sc", "-default", "-warp", "-sounddev", "dummy", "-binarymonitor",
                "-binarymonitoraddress", "ip4://127.0.0.1:%d" % port,
                "-remotemonitor", "-remotemonitoraddress", "ip4://127.0.0.1:%d" % TEXT_PORT,
                "-autostartprgmode", "1", "+autostart-delay-random"]
        if ntsc:
            args.append("-ntsc")
        if wav:
            args = [a for a in args if a not in ("-sounddev", "dummy")]
            # (in real time: in warp mode VICE makes no sound)
            args = [a for a in args if a != "-warp"]
            args += ["-sound", "-sounddev", "wav", "-soundarg", str(wav)]
        if c128:
            args += ["-go64", "-hidevdcwindow"]     # a C128 in C64 mode
        if console:
            args.append("-console")                 # no window
        if disk:
            args += ["-8", str(disk)]
        if sid:
            args += ["-sidenginemodel", {"6581": "256", "8580": "257"}[sid]]    # reSID
        args += ["-autostart", str(prg)]
        # another VICE on the port would be answering instead of this one
        try:
            socket.create_connection(("127.0.0.1", port), timeout=0.5).close()
            raise SystemExit("something already answers on port %d: another VICE?" % port)
        except OSError:
            pass
        self.process = subprocess.Popen(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        # (stopped from outside, as by timeout: close() still quits VICE)
        signal.signal(signal.SIGTERM, lambda *_: sys.exit("stopped"))
        for _ in range(100):
            try:
                self.sock = socket.create_connection(("127.0.0.1", port))
                break
            except OSError:
                time.sleep(0.1)
        else:
            raise SystemExit("VICE's binary monitor does not answer")
        # until the program has started: its frame counter (video.frames) is
        # what run() goes by.  It is when the VIC shows the screen at $c000.
        # (wait=False: from the start, for a test that stops at every frame)
        for _ in range(600 if wait else 0):
            if self.read(0xd018, 1)[0] & 0xfe == 0x02 and self.read(0xdd00, 1)[0] & 3 == 0:
                break
            self.go()
            time.sleep(0.05)
        else:
            if wait:
                raise SystemExit("the program did not start")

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

    def resource(self, name, value):
        """Set one of VICE's resources (a string)."""
        name, value = name.encode(), value.encode()
        self.command(0x52, bytes([0, len(name)]) + name + bytes([len(value)]) + value)

    def close(self):
        try:
            if self.wav:
                self.resource("SoundDeviceName", "dummy")   # the recording is written out
            self.command(0xbb)          # quit
        except OSError:
            pass
        try:
            self.process.wait(5)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.wait()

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

    def checkpoint(self, address):
        """The machine stops whenever it runs the instruction at this address."""
        self.command(0x12, struct.pack("<HHBBBB", address, address, 1, 1, 4, 0))

    def until_stopped(self):
        """Let the machine run until it stops (at a checkpoint)."""
        self.command(0xaa)
        while True:
            head = self.receive(12)
            _, _, length, kind, error, request = struct.unpack("<BBIBBI", head)
            self.receive(length)
            if kind == 0x62:                # stopped
                return

    def read(self, address, count, space=0):
        """Memory as the CPU sees it, or (space 1) drive 8's."""
        body = struct.pack("<BHHBH", 0, address, address + count - 1, space, 0)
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
        for _ in range(int(step / 0.5)):
            vice.run(0.5)
            # the game goes on: its end pages are not play
            if vice.peek("game.ships") == 0:
                raise SystemExit("the game ended: what follows would not be play")
            vice.poke("game.ships", 3)
        elapsed += step
        n += 1
    vice.hold()
    ticks1, frames1 = vice.stat()
    return (ticks1 - ticks0) & 0xffff, (frames1 - frames0) & 0xffff


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("what", choices=["speed", "peek", "shot", "profile", "run"])
    parser.add_argument("names", nargs="*")
    parser.add_argument("--wave", type=int, default=1)
    parser.add_argument("--mode", type=int, default=0, help="0 classic, 1 Conway Life, 2 HighLife, 3 rule 30, 4 rule 110")
    parser.add_argument("--seconds", type=float, default=30)
    parser.add_argument("--pal", action="store_true", help="a PAL C64 (the default is NTSC)")
    parser.add_argument("--top", type=int, default=40, help="profile: how many routines")
    parser.add_argument("--wav", help="record the sound in this file")
    parser.add_argument("--disk", help="a disk image in drive 8 (for the high scores)")
    parser.add_argument("--prg", default=str(PRG), help="another build of the program")
    parser.add_argument("--sid", choices=["6581", "8580"], help="the SID chip (VICE's default otherwise)")
    parser.add_argument("--c128", action="store_true", help="a C128 in C64 mode (x128 -go64)")
    parser.add_argument("--console", action="store_true", help="no window (VICE's -console)")
    args = parser.parse_args()
    vice = Vice(not args.pal, wav=args.wav and Path(args.wav).resolve(), disk=args.disk and Path(args.disk).resolve(),
                prg=Path(args.prg).resolve(), sid=args.sid, c128=args.c128, console=args.console)
    vice.ntsc = not args.pal
    try:
        if args.what == "run":
            vice.run(args.seconds)
        elif args.what == "peek":
            vice.run(args.seconds)
            for name in args.names:
                print(name, vice.peek(name, 2))
        elif args.what == "profile":
            # the game at its wave, a while of play, then the profiler for --seconds of play
            # (the labels first: x128 goes on running while the text monitor
            # loads them, for a long while)
            vice.text('ll "%s"' % Path(args.prg).with_suffix(".vice-mon-list"), 3)
            start_game(vice, args.wave, args.mode)
            play(vice, 3)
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
