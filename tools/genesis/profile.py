#!/usr/bin/env python3
"""Where the Genesis version's time goes: the instructions that MAME runs, by routine.

    python3 tools/genesis/profile.py [--wave N] [--mode N] [--frames N] [--start N]
                                     [--lines N] [--routine NAME]

A game is started as genesis.py speed does, and from frame --start (600: in
the middle of play) MAME's debugger writes every instruction of the 68000
that runs to a file, for --frames frames (120).  This counts them for each
routine of the program, with the cycles that the 68000 takes for each (from
MAME's own count), and prints the routines that cost most, as cycles in a
frame.  A frame has about 127,800 cycles (7.67 MHz, 60 a second).

--routine NAME prints that routine's instructions instead, with how often
each ran and what it cost: what the compiler wrote, and where it is slow.

The time in the loop that waits for the vertical blank (video.vsync) is
left out of the percentages: it is what is left of a frame.
"""
import argparse
import bisect
import collections
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import genesis

LUA = r"""
local frames = 0
local held = {}
local steps, pokes = {}, {}
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local cpu = manager.machine.devices[":maincpu"]
for frame, names in string.gmatch("@PAD@,", "(%d+):([^,]*),") do steps[tonumber(frame)] = names end
for frame, address, value in string.gmatch("@POKE@", "(%d+):(%x+)=(%x+)") do
    frame = tonumber(frame)
    pokes[frame] = pokes[frame] or {}
    table.insert(pokes[frame], {tonumber(address, 16), tonumber(value, 16)})
end
local fields = {
    a = "P1 A", b = "P1 B", c = "P1 C", start = "P1 Start",
    up = "P1 Up", down = "P1 Down", left = "P1 Left", right = "P1 Right",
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
        for _, poke in ipairs(pokes[frames]) do mem:write_u8(0xff0000 + poke[1], poke[2]) end
    end
    if frames == @START@ then
        manager.machine.debugger:command('trace trace.txt,maincpu,noloop,{tracelog "%X ",totalcycles}')
    end
    if frames == @END@ then
        manager.machine.debugger:command("trace off,maincpu")
        manager.machine:exit()
    end
end)
"""


def labels_of(image):
    """The program's routines in the order of their addresses, from the linker's map."""
    genesis.read_symbols(image)             # (makes the map)
    found = []
    for line in open(str(image.with_suffix("")) + ".map"):
        m = re.match(r"\s*0x([0-9a-f]+) (\S+):", line)
        if not m:
            continue
        address, name = int(m.group(1), 16), m.group(2)
        if address >= 0xff0000 or "." not in name:
            continue
        # p8b_game.p8s_fleet -> game.fleet; a label inside a routine belongs to the routine
        parts = name.split(".")
        if parts[-1].startswith(("p8s_", "p8_")) or len(parts) == 2:
            found.append((address, ".".join(re.sub(r"^p8[bs]_", "", p) for p in parts)))
    found.sort()
    return found


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--image", default=str(genesis.IMAGE))
    parser.add_argument("--wave", type=int, default=20)
    parser.add_argument("--mode", type=int, default=0)
    parser.add_argument("--start", type=int, default=600)
    parser.add_argument("--frames", type=int, default=120)
    parser.add_argument("--lines", type=int, default=30)
    parser.add_argument("--routine")
    args = parser.parse_args()
    image = Path(args.image)
    symbols, _ = genesis.read_symbols(image)
    labels = labels_of(image)
    starts = [a for a, _ in labels]

    play = genesis.BOOT + 4 + genesis.INTRO
    end = args.start + args.frames
    pokes = [(genesis.BOOT, genesis.address(symbols, "game.selectedWave"), args.wave >> 8),
             (genesis.BOOT, genesis.address(symbols, "game.selectedWave") + 1, args.wave & 255),
             (genesis.BOOT, genesis.address(symbols, "game.mode"), args.mode)]
    press = ["%d:a" % (genesis.BOOT + 1), "%d:" % (genesis.BOOT + 4)]
    for n in range(end // 150 + 1):
        press.append("%d:%s" % (play + n * 150, genesis.STEERING[n % len(genesis.STEERING)]))
        pokes.append((play + n * 150, genesis.address(symbols, "game.ships"), 3))
    work = Path(tempfile.mkdtemp(prefix="genesis_profile."))
    shutil.copy(image, work / "prog.gen")
    (work / "run.lua").write_text(LUA.replace("@PAD@", ",".join(press))
                                  .replace("@POKE@", ",".join("%d:%x=%x" % p for p in pokes))
                                  .replace("@START@", str(args.start)).replace("@END@", str(end)))
    env = dict(os.environ, SDL_VIDEODRIVER="dummy", SDL_AUDIODRIVER="dummy")
    subprocess.run([os.environ.get("P8P8_MAME", "mame"), "genesis", "-cart", "prog.gen", "-video", "none",
                    "-sound", "none", "-nothrottle", "-skip_gameinfo", "-debug", "-debugger", "none",
                    "-autoboot_script", "run.lua", "-cfg_directory", "cfg", "-nvram_directory", "nvram"],
                   cwd=work, env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=900)
    trace = work / "trace.txt"
    if not trace.exists():
        sys.exit("MAME wrote no trace")

    # a line: the count of cycles before the instruction, its address, the instruction
    cycles, counts = collections.Counter(), collections.Counter()
    per_address = collections.Counter()
    address_count = collections.Counter()
    text = {}
    last = None
    total = 0
    for line in open(trace, errors="replace"):
        m = re.match(r"([0-9A-F]+) ([0-9A-F]+): (.*)", line)
        if not m:
            continue
        now, address = int(m.group(1), 16), int(m.group(2), 16)
        if last is not None:
            spent = now - last[0]
            at = bisect.bisect_right(starts, last[1]) - 1
            name = labels[at][1] if at >= 0 else "?"
            cycles[name] += spent
            counts[name] += 1
            total += spent
            if args.routine and name == args.routine:
                per_address[last[1]] += spent
                address_count[last[1]] += 1
        last = (now, address)
        if args.routine:
            text.setdefault(address, m.group(3).strip())
    shutil.rmtree(work)

    frame = total / args.frames
    print("wave %d, mode %d: frames %d to %d; %.0f cycles a frame" % (args.wave, args.mode, args.start, end, frame))
    if args.routine:
        print("%s: %.0f cycles a frame" % (args.routine, cycles[args.routine] / args.frames))
        for address in sorted(per_address):
            print("  %06x %8.0f a frame %7.1f times  %s" % (
                address, per_address[address] / args.frames, address_count[address] / args.frames, text.get(address, "")))
        return
    waits = cycles.get("video.vsync", 0)
    busy = total - waits
    print("  waiting for the vertical blank: %.0f; the rest, %.0f, is 100%% below" % (waits / args.frames, busy / args.frames))
    blocks = collections.Counter()
    for name, spent in cycles.items():
        if name != "video.vsync":
            blocks[name.split(".")[0]] += spent
    print("  by block: " + ", ".join("%s %.0f" % (name, spent / args.frames) for name, spent in blocks.most_common(10)))
    for name, spent in cycles.most_common(args.lines + 1):
        if name == "video.vsync":
            continue
        print("  %5.1f%% %8.0f a frame %9.0f instructions  %s" % (
            100 * spent / busy, spent / args.frames, counts[name] / args.frames, name))


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    main()
