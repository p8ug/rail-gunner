#!/usr/bin/env python3
"""Make the NES sound data of Rail Gunner: src/nes/sound_data.p8.

    python3 tools/nes/make_sound.py

The song is northivanastan's CC0 MIDI, as tools/gametank/make_sound.py reads
it: four voices in steps of a sixteenth note.  Here they are the NES's four
channels: the riff on the first square wave, the lead on the second, the
bass on the triangle and the drums on the noise.  A bar is a pattern of 16
steps, and a voice is a list of patterns, since most bars are there more
than once.

The effects are the Commander X16 version's tables of frequency and loudness
for each frame (src/cx16/audio_platform.p8), as a square wave's period and
volume and the noise's.  An effect borrows the first square wave from the
riff, and the noise from the drums when it has noise.

The song needs mido, which is not installed here: it is read from the wheel
in tools/python.  The result is checked in, so a build does not run this.
"""
import importlib.util
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools" / "python" / "mido-1.3.3-py3-none-any.whl"),
                str(ROOT / "tools" / "python" / "packaging-26.4-py3-none-any.whl")]
# the GameTank's tool has this one's name
_spec = importlib.util.spec_from_file_location("gametank_sound", ROOT / "tools" / "gametank" / "make_sound.py")
gametank = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(gametank)

OUT = ROOT / "src" / "nes" / "sound_data.p8"
CLOCK = 111860.8            # a square wave's frequency is this / (period + 1)
LOWEST = 33                 # the MIDI note of the periods' first entry
NOTES = 60
BAR = 16
NOISE_PERIODS = [4, 8, 16, 32, 64, 96, 128, 160, 202, 254, 380, 508, 762, 1016, 2034, 4068]


def period(hertz):
    return max(8, min(2047, round(CLOCK / hertz - 1)))


def note_period(note):
    return period(440 * 2 ** ((note - 69) / 12))


# ---------------------------------------------------------------- the song

def song():
    """The patterns (16 bytes each) and, for each of the four voices, its bars' patterns."""
    riff, lead, bass, drums = gametank.song_steps()
    length = max(max(steps) for steps in (riff, lead, bass, drums)) + 1
    bars = length // BAR                # the song's last step alone is left off: it begins again there
    patterns, orders = [], []

    def code(voice, event):
        if event is None:
            return 0                    # nothing begins
        note, instrument = event
        if instrument == 0:
            return 1                    # the note ends
        if voice == 3:
            return 2 if instrument == gametank.KICK else 3
        midi = note + 12                # the GameTank's notes are an octave down
        if voice == 2:
            midi += 12                  # the triangle sounds an octave below a square wave's period
        if not LOWEST <= midi < LOWEST + NOTES:
            raise SystemExit("a note of voice %d is outside the table: %d" % (voice, midi))
        return 2 + midi - LOWEST

    for voice, steps in enumerate((riff, lead, bass, drums)):
        order = []
        for bar in range(bars):
            pattern = bytes(code(voice, steps.get(bar * BAR + n)) for n in range(BAR))
            if pattern not in patterns:
                patterns.append(pattern)
            order.append(patterns.index(pattern))
        orders.append(order)
    return patterns, orders, bars


# ---------------------------------------------------------------- the effects

def hertz(word):
    """The frequency of a frequency word of VERA's PSG."""
    return word * 48828.125 / 131072


def loudness(gain, scale):
    return max(0, min(15, round(gain * scale * 15 / 63)))


def grain_period(word):
    """The noise channel's period (0 a hiss, 15 a rumble) for a VERA noise frequency."""
    rate = hertz(word)
    if rate < 20:
        return 15
    return max(1, min(15, round(15 - math.log2(rate / 100) * 1.7)))


def effect(priority, tone, gain, grain=None, noise=None, scale=0.75, hold=1):
    """An effect's frames: for each, a square wave's period and volume, and the noise's."""
    frames = []
    for n in range(len(tone)):
        hiss = loudness(noise[n], scale) if noise else 0
        volume = loudness(gain[n], scale) if hertz(tone[n]) >= 20 else 0
        rate = (grain[n] if isinstance(grain, list) else grain) if hiss else 0
        frame = (period(hertz(tone[n])) if volume else 0, volume, grain_period(rate) if hiss else 0, hiss)
        frames += [frame] * hold
    while frames and frames[-1][1] == 0 and frames[-1][3] == 0:
        frames.pop()
    return priority, frames


def effects():
    t = gametank.x16_tables()
    menu_tone = [1120] + [820 + left * 70 for left in (4, 3, 2, 1)]
    # A shot, a hit and a blast share a channel here as on the GameTank, and
    # are cut down as there: with the guns at full auto and many hits they
    # must be short.  The higher number is not cut off by the lower one.
    return [
        ("MENU", effect(2, menu_tone, t["menu_gain"][:5], scale=0.5)),
        ("DRY", effect(2, t["dry_pitch"], t["dry_gain"], grain=t["dry_pitch"], noise=t["dry_gain"])),
        ("PICKUP", effect(3, t["pickup_pitch"], t["pickup_gain"])),
        ("SHOT", effect(1, t["shot_pitch"][:3], t["shot_gain"][:3], scale=0.4)),
        ("HIT", effect(2, t["hit_pitch"][2:5], [48, 35, 18], grain=4410, noise=[40, 0, 0], scale=0.6)),
        ("BLAST", effect(4, t["blast_pitch"][0:14:2], t["blast_gain"][0:14:2], grain=t["blast_grain"][0:14:2],
                         noise=[50, 30, 20, 0, 0, 0, 0], hold=2)),
        ("WARN", effect(3, t["warn_pitch"], t["warn_gain"])),
        ("LAUNCH", effect(3, t["launch_pitch"], t["launch_gain"], grain=t["launch_grain"], noise=t["launch_noise"])),
        ("DOWN", effect(5, t["down_pitch"], t["down_gain"], grain=t["down_grain"], noise=t["down_noise"])),
        ("START", effect(5, t["start_pitch"], t["start_gain"])),
        ("WAVE_LOW", effect(4, t["wave_pitch"], t["wave_gain"], grain=8600, noise=t["wave_noise"])),
        ("WAVE_HIGH", effect(4, [p + 590 if p else 0 for p in t["wave_pitch"]], t["wave_gain"],
                             grain=8600, noise=t["wave_noise"])),
    ]


# ---------------------------------------------------------------- the file

def rows(values, indent="            "):
    values = list(values)
    return "\n".join(indent + ".byte " + ",".join("%d" % v for v in values[n:n + 16])
                     for n in range(0, len(values), 16))


def main():
    patterns, orders, bars = song()
    made = effects()
    periods = [note_period(LOWEST + n) for n in range(NOTES)]
    lines = [
        "; Rail Gunner's sound data for the NES: made by tools/nes/make_sound.py from",
        "; \"Punch Your Way Through\" by northivanastan (CC0 1.0) and from the X16",
        "; version's sound effects.  src/nes/audio_platform.p8 plays it.",
        "",
        "sounddata {",
        "    %option force_output, overlay_safe",
        "",
        "    const ubyte BARS = %d                ; the song's length; a bar is 16 steps" % bars,
        "    const ubyte PATTERNS = %d" % len(patterns),
    ]
    for number, (name, _) in enumerate(made):
        lines.append("    const ubyte %s = %d" % (name, number))
    lines += [
        "",
        "    %asm {{",
        "; a square wave's period for a note, from MIDI note %d up" % LOWEST,
        "periodLo",
        rows(p & 255 for p in periods),
        "periodHi",
        rows(p >> 8 for p in periods),
        "; for each voice (riff, lead, bass, drums) the pattern of each bar",
        "order",
    ]
    for order in orders:
        lines.append(rows(order))
    lines += [
        "; a pattern: for each of its 16 steps 0 (nothing begins), 1 (the note ends) or a",
        "; note + 2; for the drums 2 is the kick and 3 the snare",
        "patterns",
    ]
    for pattern in patterns:
        lines.append(rows(pattern))
    lines += [
        "patternLo  .for n := 0, n < p8c_PATTERNS, n += 1",
        "               .byte <(patterns + n * 16)",
        "           .endfor",
        "patternHi  .for n := 0, n < p8c_PATTERNS, n += 1",
        "               .byte >(patterns + n * 16)",
        "           .endfor",
        "; an effect: how many frames, what it is not cut off by (bit 7: it has noise),",
        "; and where its frames are.  A frame is the square wave's period (low, high),",
        "; its volume, and the noise's period * 16 + its volume.",
        "effectFrames",
        rows(len(frames) for _, (_, frames) in made),
        "effectRank",
        rows(priority | (0x80 if any(f[3] for f in frames) else 0) for _, (priority, frames) in made),
        "effectLo",
        "            .byte " + ",".join("<effect%d" % n for n in range(len(made))),
        "effectHi",
        "            .byte " + ",".join(">effect%d" % n for n in range(len(made))),
    ]
    for number, (name, (_, frames)) in enumerate(made):
        lines.append("effect%d                                 ; %s" % (number, name))
        for tone, volume, grain, hiss in frames:
            lines.append("            .byte %d,%d,%d,%d" % (tone & 255, tone >> 8, volume, grain * 16 + hiss))
    lines += ["    }}", "}", ""]
    OUT.write_text("\n".join(lines))
    size = 2 * NOTES + 4 * bars + 18 * len(patterns) + sum(4 + 4 * len(f) for _, (_, f) in made)
    print("%s: %d bars, %d patterns, %d effects, %d bytes" % (OUT.relative_to(ROOT), bars, len(patterns), len(made), size))


if __name__ == "__main__":
    main()
