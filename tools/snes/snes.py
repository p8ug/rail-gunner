#!/usr/bin/env python3
"""Run the SNES version in MAME without a window: a picture, or the speed of a game.

    python3 tools/snes/snes.py shot FILE.png [--frames N] [--press 60:start,70:] [--poke game.mode=3]
    python3 tools/snes/snes.py speed [--wave N] [--mode N] [--seconds N] [--shot FILE.png]

It needs MAME (`mame`, or what MAME names) and MAME's ROM of the SNES's sound
chip, snes/spc700.rom, in the directory that SNES_ROMS names.

shot: the picture after some frames.  --press is what is held on the first
controller from which frame on (b y select start up down left right a x l
r, joined with +); --poke writes a variable of the program, by its name, at
frame 60.  --save names the file that is the cartridge's battery.

speed: from the title page into a game at that wave and mode, fire held and
the ship steered about, as tools/nes/game.py does.  The speed is the game's
ticks for the frames in which it was playing.  --mode: 0 classic, 1 Conway
Life, 2 HighLife, 3 rule 30, 4 rule 110.
"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "nes"))
from nth import read_symbols        # (the same files beside the image)

IMAGE = ROOT / "build" / "snes" / "rail_gunner.sfc"
BOOT = 60               # frames until the title page waits
INTRO = 80              # from the button to play, past the wave's banner
STEERING = ["b", "b+left", "b", "b+right", "b+up", "b+right", "b+down", "b+left"]

LUA = r"""
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local frames = 0
local held = {}
local steps, pokes, shots = {}, {}, {}
for frame, names in string.gmatch("@PAD@,", "(%d+):([^,]*),") do steps[tonumber(frame)] = names end
for frame, address, value in string.gmatch("@POKE@", "(%d+):(%x+)=(%x+)") do
    frame = tonumber(frame)
    pokes[frame] = pokes[frame] or {}
    table.insert(pokes[frame], {tonumber(address, 16), tonumber(value, 16)})
end
for frame in string.gmatch("@SHOTS@", "(%d+)") do shots[tonumber(frame)] = true end
local watch = {}
for address in string.gmatch("@WATCH@", "(%x+)") do table.insert(watch, tonumber(address, 16)) end
local log = io.open("log.txt", "w")
local fields = {
    b = "P1 B", y = "P1 Y", select = "P1 Select", start = "P1 Start",
    up = "P1 Up", down = "P1 Down", left = "P1 Left", right = "P1 Right",
    a = "P1 A", x = "P1 X", l = "P1 L", r = "P1 R",
}
local function find(label)
    for tag, port in pairs(manager.machine.ioport.ports) do
        if port.fields[label] then return port.fields[label] end
    end
    return nil
end
emu.register_frame_done(function()
    frames = frames + 1
    if steps[frames] then
        for name, field in pairs(held) do field:set_value(0) end
        held = {}
        for name in string.gmatch(steps[frames], "[^+]+") do
            local field = find(fields[name])
            if field then field:set_value(1); held[name] = field end
        end
    end
    if pokes[frames] then
        for _, poke in ipairs(pokes[frames]) do mem:write_u8(0x7e0000 + poke[1], poke[2]) end
    end
    local row = {}
    for _, address in ipairs(watch) do table.insert(row, mem:read_u8(0x7e0000 + address)) end
    log:write(table.concat(row, " "), "\n")
    if shots[frames] then manager.machine.video:snapshot() end
    if frames >= @FRAMES@ then
        log:close()
        local from, count = @DUMP@
        if count > 0 then
            local out = io.open("dump.bin", "wb")
            for at = from, from + count - 1 do out:write(string.char(mem:read_u8(0x7e0000 + at))) end
            out:close()
        end
        manager.machine:exit()
    end
end)
"""


def run(image, frames, press="", pokes=(), watch=(), shots=(), save=None, sound=False, dump=None):
    """Run the image for some frames.  pokes: (frame, address, value); watch: addresses,
    read after every frame; sound: MAME records what is played, as out.wav; dump: (address, count) of RAM
    that is written to dump.bin at the end.  Returns the
    watched bytes of each frame, the pictures' files and the directory they are in."""
    roms = os.environ.get("SNES_ROMS")
    if not roms:
        sys.exit("SNES_ROMS must name the directory that has MAME's snes/spc700.rom")
    work = Path(tempfile.mkdtemp(prefix="snes_run."))
    shutil.copy(image, work / "prog.sfc")
    if save and Path(save).exists():
        (work / "nvram" / "snes").mkdir(parents=True)
        shutil.copy(save, work / "nvram" / "snes" / "prog.nv")
    lua = (LUA.replace("@PAD@", press)
           .replace("@POKE@", ",".join("%d:%x=%x" % p for p in pokes))
           .replace("@SHOTS@", ",".join(str(s) for s in shots))
           .replace("@WATCH@", ",".join("%x" % w for w in watch))
           .replace("@FRAMES@", str(frames))
           .replace("@DUMP@", "%d,%d" % (dump or (0, 0))))
    (work / "run.lua").write_text(lua)
    env = dict(os.environ, SDL_VIDEODRIVER="dummy", SDL_AUDIODRIVER="dummy")
    done = subprocess.run([os.environ.get("P8P8_MAME", "mame"), "snes", "-rompath", roms, "-cart", "prog.sfc",
                           "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                           "-snapshot_directory", ".", "-autoboot_script", "run.lua",
                           "-cfg_directory", "cfg", "-nvram_directory", "nvram"]
                          + (["-wavwrite", "out.wav"] if sound else []),
                          cwd=work, env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=600)
    if not (work / "log.txt").exists():
        sys.exit("MAME did not run the image:\n" + done.stdout[-400:] + done.stderr[-400:])
    log = [[int(v) for v in line.split()] for line in open(work / "log.txt")]
    pictures = sorted((work / "snes").glob("*.png")) if (work / "snes").exists() else []
    if save:
        for kept in (work / "nvram").rglob("*"):
            if kept.is_file():
                shutil.copy(kept, save)
    return log, pictures, work


def address(symbols, name):
    return symbols[name] & 0xffff


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("what", choices=["shot", "speed"])
    parser.add_argument("file", nargs="?")
    parser.add_argument("--image", default=str(IMAGE))
    parser.add_argument("--frames", type=int, default=120)
    parser.add_argument("--press", default="")
    parser.add_argument("--poke", action="append", default=[])
    parser.add_argument("--save")
    parser.add_argument("--wave", type=int, default=1)
    parser.add_argument("--mode", type=int, default=0)
    parser.add_argument("--seconds", type=int, default=60)
    parser.add_argument("--step", type=int, default=150, help="frames between changes of the steering (150)")
    parser.add_argument("--shot")
    args = parser.parse_args()
    image = Path(args.image)
    symbols, _ = read_symbols(image)

    if args.what == "shot":
        pokes = []
        for poke in args.poke:
            name, value = poke.split("=")
            pokes.append((BOOT, address(symbols, name), int(value, 0)))
        _, pictures, work = run(image, args.frames, args.press, pokes, shots=[args.frames], save=args.save)
        shutil.copy(pictures[-1], args.file)
        shutil.rmtree(work)
        return

    play = BOOT + 4 + INTRO
    frames = args.seconds * 60
    pokes = [(BOOT, address(symbols, "game.selectedWave"), args.wave & 255),
             (BOOT, address(symbols, "game.selectedWave") + 1, args.wave >> 8),
             (BOOT, address(symbols, "game.mode"), args.mode)]
    press = ["%d:b" % (BOOT + 1), "%d:" % (BOOT + 4)]
    for n in range(frames // args.step):
        press.append("%d:%s" % (play + n * args.step, STEERING[n % len(STEERING)]))
        pokes.append((play + n * args.step, address(symbols, "game.ships"), 3))    # the game does not end
    watch = [address(symbols, name) for name in ("game.phase", "game.waveIntro", "game.shipLost", "game.wave")]
    log, pictures, work = run(image, play + frames, ",".join(press), pokes, watch, shots=[play + frames])
    rows = log[play - 1:]
    ticks = playing = 0
    longest = run_length = 0
    for a, b in zip(rows, rows[1:]):
        if a[1] or a[2] or b[1] or b[2]:
            continue
        playing += 1
        if a[0] != b[0]:
            # (two when the tick before began just after its frame was looked at; the
            # count begins anew with a wave, which is no tick)
            step = (b[0] - a[0]) & 255
            ticks += step if step <= 2 else 1
            run_length = 0
        else:
            run_length += 1
            longest = max(longest, run_length)
    print("wave %d, mode %d: %d ticks in %d frames of play: %.1f%% of full speed; the wave at the end: %d" % (
        args.wave, args.mode, ticks, playing, 100 * ticks / max(1, playing), rows[-1][3]))
    print("  frames without a tick: %d; the most in a row: %d" % (playing - ticks, longest))
    if args.shot and pictures:
        shutil.copy(pictures[-1], args.shot)
    shutil.rmtree(work)


if __name__ == "__main__":
    main()
