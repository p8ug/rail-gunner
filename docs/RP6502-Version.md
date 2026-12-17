# Rail Gunner on the Picocomputer 6502

The [Picocomputer 6502](https://picocomputer.github.io/) version is `rail_gunner.rp6502`, a ROM file of the machine. `make rp6502` builds it from the source as `build/rp6502/rail_gunner.rp6502` ([build guide](../BUILD.md#picocomputer-6502)). It is not in a release yet.

## Running it

**On a Picocomputer:** copy `rail_gunner.rp6502` to the USB drive and type `LOAD rail_gunner.rp6502` in the monitor. `INSTALL rail_gunner.rp6502` keeps it in the machine's flash, where `SET BOOT` can start it when the machine is switched on ([the machine's manual](https://picocomputer.github.io/pico.html)).

**In the emulator:** rp6502-emu for Windows, macOS and Linux is on the [releases page](https://github.com/picocomputer/rp6502/releases/latest) ([how to install it](https://picocomputer.github.io/emu.html)). Start it with the game, `rp6502-emu rail_gunner.rp6502`, or drop the file on its window. It is not signed: on Windows, SmartScreen warns the first time (More info, then Run anyway); on macOS, allow it under System Settings, Privacy & Security, Open Anyway. The emulator is also a core of RetroArch (Picocomputer 6502, in Online Updater, Core Downloader), for Android, iPhone, iPad and Apple TV: open the ROM with Load Content.

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | Arrow keys | D-pad or left stick |
| Fire or select | Space, Z or X | A or B |
| Pause | Enter | Start |
| Go back | Escape or C | Select |

## How it differs

- The picture is the X16's: 40 by 30 cells, the arena with its grid of lines and the HUD above and below it. The text is in the Picocomputer's own font.
- The music and the effects are the host version's, on the eight channels of the machine's sound generator: the riff, the lead, the bass and the drums, an effect's tone and its noise, and two for the shot. The shot's burst of noise borrows the effect's noise channel when the effect has no noise.
- Every mode runs at full speed, the busiest waves too.

## Saving

The high scores are kept on the machine's `SAVE:` drive, which a Picocomputer keeps in `rail_gunner.sav` beside the ROM on the USB drive (an installed ROM: in the current directory when it starts). The emulator keeps it beside the ROM too, and RetroArch in its save directory. Copy that file to keep the scores or to take them to another machine; delete it to start with an empty table. When a save fails, the page says so and the score is kept until the game is switched off.

If the drive gives disk errors while a gamepad is plugged in, the USB hub may not have enough power for both: give the hub power, or the drive a port of its own.

## Testing

`make test-rp6502` plays the game in rp6502-emu, without a window: the pages, a game in every mode with a floor for its speed, pause, the end of a game and the saved scores. `python3 tools/rp6502/hear.py` looks for every note of the song in the emulator's recording. It has been played on an RP6502: the classic game and higher waves, with the keyboard and a gamepad, and the high scores were still there after a reset.
