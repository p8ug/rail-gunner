#!/usr/bin/env python3
"""Are the drones on the NES's screen where and what the game says?

    python3 tools/nes/drones.py [--image FILE.nes]

The NES's video block draws the drones itself and erases only those that
moved (video.drawDrones()).  This plays some waves and looks at the map
after every tick that ended within its frame: every drone that lives is in
its cell as game.drawObjects() would draw it (but under a rail pod or a rail
gun's shot, which are drawn after the drones), and no cell shows a drone
where none is.
"""
import argparse
import subprocess
from pathlib import Path

from nth import NTH, ROOT, read_symbols

IMAGE = ROOT / "build" / "nes" / "rail_gunner.nes"
SHADE = [0, 0, 64, 32, 64, 32, 0, 0, 64, 64, 64, 0, 0, 32, 0, 0]       # video's shadeBase
ARRAYS = ["ex", "ey", "hp", "kind", "hasLeader", "volatileDrone"]
RAIL_PODS = 16                  # game.RAIL_PODS
DRONE_TILES = (6, 7, 8, 9, 27)          # shard, train, patrol, armored, train with its wings up: less 127


def wanted(i, v):
    """The map's byte for drone i, by the rules of game.drawObjects()."""
    kind = v["kind"][i]
    if kind == 0:
        tile, shade = 134, 3
        if v["mode"] == 0 and (v["phase"] + i) & 8:
            tile = 154
        if v["hasLeader"][i]:
            shade = 4
        if v["volatileDrone"][i]:
            shade = 8
    else:
        shade = 8 if kind == 1 else (15 if kind == 3 else 2)
        if v["volatileDrone"][i]:
            shade = 8
        tile = 133 if kind == 3 else 134 + kind
    return tile - 127 + SHADE[shade]


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--image", default=str(IMAGE))
    args = parser.parse_args()
    image = Path(args.image)
    out = image.parent
    symbols, _ = read_symbols(image)
    watch = [symbols["game." + name] + i for name in ARRAYS for i in range(36)]
    watch += [symbols["game." + name] for name in ("mode", "phase", "droneLimit", "waveIntro", "shipLost")]
    watch += list(range(0x400, 0x400 + 960))
    # what the game draws after the drones, and so over them
    pods = symbols["game.railPodAge"], symbols["game.railPodX"], symbols["game.railPodY"]
    watch += [address + i for address in pods for i in range(RAIL_PODS)]
    watch += [symbols["game." + name] for name in ("railShotActive", "railShotX", "railShotY")]
    failed = False
    for wave, mode in [(1, 0), (6, 0), (12, 0), (20, 0), (40, 0), (8, 3), (20, 3), (20, 4), (9, 1)]:
        script = ["60 poke %x %x" % (symbols["game.selectedWave"], wave), "60 poke %x %x" % (symbols["game.mode"], mode),
                  "61 pad 80", "64 pad 0", "150 pad 80", "400 pad 81", "700 pad 82", "1000 pad 84", "1300 pad 88"]
        script += ["%d poke %x 3" % (frame, symbols["game.ships"]) for frame in range(1100, 1800, 100)]
        script.sort(key=lambda line: int(line.split()[0]))
        (out / "drones.script").write_text("\n".join(script) + "\n")
        subprocess.run([str(NTH), str(image), "--script", str(out / "drones.script"), "--frames", "1800",
                        "--idle", "%x-%x" % (symbols["video.vsync"], symbols["video.present"] - 1),
                        "--watch", ",".join("%x" % a for a in watch), "--log", str(out / "drones.log")], check=True)
        ticks = cells = wrong = ghosts = 0
        for line in open(out / "drones.log"):
            row = [int(x) for x in line.split()]
            values = row[6:]
            v = {name: values[n * 36:(n + 1) * 36] for n, name in enumerate(ARRAYS)}
            v["mode"], v["phase"], limit, intro, lost = values[216:221]
            if row[0] < 200 or intro or lost or row[1] + row[2] > 29000:
                continue                # not in play, or the tick is not over at the frame's end
            grid = values[221:221 + 960]
            rest = values[221 + 960:]
            over = {(rest[RAIL_PODS + i], rest[2 * RAIL_PODS + i]) for i in range(RAIL_PODS) if rest[i]}
            if rest[3 * RAIL_PODS]:
                over.add((rest[3 * RAIL_PODS + 1], rest[3 * RAIL_PODS + 2]))
            ticks += 1
            where = {}
            for i in range(limit):
                if v["hp"][i] and 3 <= v["ey"][i] < 28:
                    where.setdefault((v["ex"][i], v["ey"][i]), set()).add(wanted(i, v))
            cells += len(where)
            for (x, y), codes in where.items():
                if (x, y) not in over and grid[(y - 1) * 32 + x + 1] & 0x7f not in codes:
                    wrong += 1
            for y in range(4, 27):
                for x in range(1, 29):
                    code = grid[(y - 1) * 32 + x + 1]
                    if code and code < 96 and code & 31 in DRONE_TILES and (x, y) not in where:
                        ghosts += 1
        print("wave %d, mode %d: %d ticks, %d drones' cells, %d not as the game says, %d cells with a drone that is not there" % (
            wave, mode, ticks, cells, wrong, ghosts))
        failed = failed or wrong or ghosts
    raise SystemExit(1 if failed else 0)


if __name__ == "__main__":
    main()
