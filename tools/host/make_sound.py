#!/usr/bin/env python3
"""Make the host version's sound data of Rail Gunner: src/host/sound_data.p8.

    python3 tools/host/make_sound.py

The same song, effects and shot as the MEGA65 version's (tools/mega65/make_sound.py,
whose tables and volumes this uses), for p8p8's host_audio: a pitch is in 16ths of a
hertz (host_audio.voice_fine), a noise's pitch is how many new random levels it has a
second, also in 16ths, and a volume is 0 to 15.  Everything is a plain array: the host
has no assembler for bytes behind a label.

The result is checked in, so a build does not run this.
"""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("mega65_sound", ROOT / "tools" / "mega65" / "make_sound.py")
m65 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(m65)
nes = m65.nes

OUT = ROOT / "src" / "host" / "sound_data.p8"


def fine(hertz):
    """A pitch in 16ths of a hertz."""
    return max(1, round(hertz * 16))


def array(kind, name, values, comment=None):
    values = list(values)
    lines = []
    if comment:
        lines.append("    ; " + comment)
    lines += ["    %s[%d] %s = [" % (kind, len(values), name), m65.rows(values), "    ]"]
    return lines


def main():
    patterns, orders, bars = nes.song()
    made = nes.effects()
    pitches = [fine(440 * 2 ** ((nes.LOWEST + n - 69) / 12)) for n in range(nes.NOTES)]
    tone, toneVolume, hum, humVolume, starts = [], [], [], [], []
    for _, (_, effect) in made:
        starts.append(len(tone))
        for period, volume, grain, hiss in effect:
            tone.append(fine(nes.CLOCK / (period + 1)) if volume else 0)
            toneVolume.append(m65.level(volume * 3))
            hum.append(fine(1789773 / nes.NOISE_PERIODS[grain]) if hiss else 0)
            humVolume.append(m65.level(hiss * 3))
    t = nes.gametank.x16_tables()
    shot = range(m65.SHOT_FRAMES)
    lines = [
        "; Rail Gunner's sound data for the host (p8p8's host_audio): made by",
        "; tools/host/make_sound.py from \"Punch Your Way Through\" by northivanastan",
        "; (CC0 1.0) and from the X16 version's sound effects.  src/host/audio_platform.p8",
        "; plays it.  A pitch is in 16ths of a hertz (a noise's: its new levels a second),",
        "; a volume 0 to 15.",
        "",
        "sounddata {",
        "    const ubyte BARS = %d                ; the song's length; a bar is 16 steps" % bars,
        "    const ubyte PATTERNS = %d" % len(patterns),
        "    const ubyte BASS_VOLUME = %d" % m65.level(m65.BASS_VOLUME),
    ]
    for number, (name, _) in enumerate(made):
        lines.append("    const ubyte %s = %d" % (name, number))
    lines += [""]
    lines += array("long", "pitch", pitches, "a note's pitch, from MIDI note %d up" % nes.LOWEST)
    lines += array("ubyte", "shape", (m65.level(v) for v in m65.SHAPE),
                   "the loudness of a note's 16 frames: the riff plucked, the lead held")
    lines += array("long", "drumPitch", (fine(m65.SNES_NOISE_HZ[r]) for r in m65.DRUM_RATE),
                   "the kick and the snare, a frame at a time: the noise's pitch and volume")
    lines += array("ubyte", "drumVolume", (m65.level(v) for v in m65.DRUM_VOLUME))
    lines += array("ubyte", "order", (n for order in orders for n in order),
                   "for each voice (riff, lead, bass, drums) the pattern of each bar")
    lines += array("ubyte", "patterns", (n for pattern in patterns for n in pattern),
                   "a pattern: for each of its 16 steps 0 (nothing begins), 1 (the note ends) or a "
                   "note + 2; for the drums 2 is the kick and 3 the snare")
    lines += [
        "    ; an effect: how many frames, what it is not cut off by (bit 7: it has noise),",
        "    ; and the first of its frames",
        "    ubyte[%d] effectFrames = [%s]" % (len(made), ", ".join(str(len(f)) for _, (_, f) in made)),
        "    ubyte[%d] effectRank = [%s]" % (len(made), ", ".join(
            str(priority | (0x80 if any(f[3] for f in effect) else 0)) for _, (priority, effect) in made)),
        "    ubyte[%d] effectStart = [%s]" % (len(made), ", ".join(str(s) for s in starts)),
    ]
    lines += array("long", "frameTone", tone, "the effects' frames: the tone's pitch and volume, the noise's")
    lines += array("ubyte", "frameToneVolume", toneVolume)
    lines += array("long", "frameNoise", hum)
    lines += array("ubyte", "frameNoiseVolume", humVolume)
    lines += [
        "    ; the shot, a frame at a time: its pulse's pitch and volume, its sawtooth's, its",
        "    ; noise's pitch and volume",
        "    const ubyte SHOT_FRAMES = %d" % m65.SHOT_FRAMES,
        "    long[%d] shotPitch = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(fine(nes.hertz(t["shot_pitch"][n]))) for n in shot)),
        "    ubyte[%d] shotVolume = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(m65.level(t["shot_gain"][n] * m65.SHOT_LOUD[0] / 63)) for n in shot)),
        "    long[%d] shotBody = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(fine(nes.hertz(t["shot_body"][n]))) for n in shot)),
        "    ubyte[%d] shotBodyVolume = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(m65.level(t["shot_body_gain"][n] * m65.SHOT_LOUD[1] / 63)) for n in shot)),
        "    long[%d] shotNoisePitch = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(fine(nes.hertz(t["shot_grain"][n]))) for n in shot)),
        "    ubyte[%d] shotNoise = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(m65.level(t["shot_noise"][n] * m65.SHOT_LOUD[2] / 63)) for n in shot)),
        "}",
        "",
    ]
    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text("\n".join(lines))
    print("%s: %d bars, %d patterns, %d effects, %d effect frames" % (
        OUT.relative_to(ROOT), bars, len(patterns), len(made), len(tone)))


if __name__ == "__main__":
    main()
