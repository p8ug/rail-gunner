#!/usr/bin/env python3
"""Make the C64 sound data of Rail Gunner: src/c64/sound_data.p8.

    python3 tools/c64/make_sound.py

The MEGA65's data (tools/mega65/make_sound.py: the song, the X16 version's
effects, volumes 0 to 15) for the SID of an NTSC C64, whose clock is
1022727 Hz: a pitch is the frequency register that gives the same note
there.  (A PAL C64's SID runs at 985248 Hz: there the notes are about two
thirds of a semitone lower, and the song, a frame at a time, a sixth
slower.)

The result is checked in, so a build does not run this.
"""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("mega65_sound", ROOT / "tools" / "mega65" / "make_sound.py")
mega65 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(mega65)

NTSC_CLOCK = 1022727

if __name__ == "__main__":
    mega65.main(out=ROOT / "src" / "c64" / "sound_data.p8", clock=NTSC_CLOCK, machine="the C64 (NTSC)",
                made_by="tools/c64/make_sound.py", player="src/c64/audio_platform.p8")
