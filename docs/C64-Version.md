# Rail Gunner on the Commodore 64

Releases after 1.4.0 include the C64 version as `railgunner.prg` ([releases](https://github.com/p8ug/rail-gunner/releases)). Copy it to a disk, then type `LOAD "RAILGUNNER",8` and `RUN`. In VICE, `x64sc railgunner.prg` starts it. `make c64` builds it from the source ([build guide](../BUILD.md#c64)) as `build/c64/railgunner.prg`. (In 1.4.0, `railgunner.prg` was the MEGA65 version, which is now `railgunner65.prg`.)

The version is made for NTSC machines; it has not been tried on a PAL one. A C128 runs it in C64 mode (`GO64`, or hold the Commodore key while switching it on). It finds out that it is on a C128 and runs the processor at 2 MHz while the border is drawn, so it is faster there. On a C64 Ultimate in turbo mode (tried at 20 MHz) it runs at full speed.

| Action | Keyboard | Joystick in port 2 |
|---|---|---|
| Move | Cursor keys (with Shift for up and left) | Stick |
| Fire or select | Space or Z | Fire button |
| Pause | Return | |
| Go back | C or RUN/STOP | |

## How it differs

- The C64's text screen has 25 rows, so the arena shows 25 of the X16's 30: the arena itself, its grid and its bottom edge. The score, the wave and the ships left (the HUD) are in the top row, where the X16 has the arena's top bar.
- The picture changes every other tick, 30 times a second. The game itself still runs 60 ticks a second.
- Early waves run at full speed. In later waves, with many drones, a C64 slows to about two thirds of full speed, and a C128 in C64 mode to about four fifths.
- The music and the effects are arranged for the SID's three voices: the riff, the lead, and the bass with the drums. An effect borrows the riff's voice and, for its noise, the bass's.

## Saving

The high scores are saved to `railgunner.sco` and `railgunner.bak` on the disk in drive 8, which has to be writable. While the drive works, for a second or two, the page says SAVING... and the game does not read the buttons; when a save fails, the page says so and waits for Space or Fire.

## Testing

`make test-c64` plays the game in VICE on a C64 and on a C128 in C64 mode: the pages, a game in every mode with a floor for its speed, pause, the end of a game and the saved scores. It has been played, with scores saved and loaded, in VICE on a C64 and a C128 and on a C64 Ultimate.
