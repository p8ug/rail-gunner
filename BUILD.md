# Build Rail Gunner

Extract the entire ZIP. The build uses the included p8p8 0.13.0 compiler, standard library, and 64tass 1.60.3243 assembler. The normal build works offline and needs only the host OS and its standard runtime.

| Host | From a terminal in the extracted directory |
|---|---|
| Windows x64 | Run `build.cmd` in Command Prompt |
| Linux x86-64 with glibc 2.38 or newer | Run `sh build.sh` |

Both scripts write **`build/RAILGUN.PRG`**, the Commander X16 version. `src/rail_gunner.p8` is the main Prog8 source file; the scripts add `src/cx16` to the compiler's source directories. See [README.md](README.md) for loading the PRG on the X16 and running it in an emulator.

The archive includes the released binary as `RAILGUN-1.0-REFERENCE.PRG`, with SHA-256 `df48d71bd8f935235105e186d6bd79f238af306d84e9017bed78bf9ce92f6a3e`. The 1.0 sources (commit `e661603`) build it byte for byte with the tools bundled in that commit (p8p8 0.6.0); a later p8p8 makes a different program from them. The reference is the historical 1.0 release. The current game builds for both platforms.

## GameTank

`make` builds both versions with the `p8c` on the path: `build/cx16/rail_gunner.prg` and `build/gametank/rail_gunner.gtr`, the image of the 2 MB cartridge. Install [upstream p8p8 0.11.1](https://github.com/gillham/p8p8/releases/tag/v0.11.1), which also builds the NES, the SNES, the Genesis, the MEGA65 and the C64 version (the GameTank version needs 0.11.1, which saves in banks 191 and 254; with an older p8p8 the X16 version builds from 0.7.0, the NES and the SNES from 0.8.0, the Genesis and the C64 from 0.9.1, the MEGA65 from 0.10.0), and put its `bin` directory and 64tass on the path. `make run` starts the image in [GameTankEmulator](https://github.com/clydeshaffer/GameTankEmulator). Draft and stable releases include both GameTank images as separate downloads and in the runtime ZIP; releases after 1.1.0 also include the NES and the SNES image.

The p8p8 has to be one whose GameTank startup code makes the pins outputs that change the cartridge's bank (`startup.asm` sets `VIA1DDRA`; in p8p8 since 27 November 2026). With an older one the image runs in GameTankEmulator and stops on a black screen after the logo on a console; `make test` fails with it too, on every line.

### On a console

Beside each image the build writes a copy for `gtld`, `rail_gunner-flash.gtr` (`tools/gametank/flash_image.py`): the banks that the program does not use are `$00` in it where the compiler writes `$ff`, and `gtld` leaves out a bank that is all `$00`. Writing it takes about 25 seconds; all 128 banks take many times that. Use the plain `.gtr` for the emulator and the tests.

The gamepad goes in port 1. A port with nothing in it reads as all buttons held.

`make debug` builds `build/gametank-debug/rail_gunner.gtr` (and its `-flash.gtr`), for a console that does not get to the title page or does something the emulator does not. After the logo it shows:

- what the console reads from the banks 128-130, twice: the bank, its first four bytes and the sum of its bytes. `make debug` prints what the lines have to be;
- what the library reads from the two gamepads, as it changes. START goes on, and so do 40 seconds;
- a block for every step on the way to the title page, written into the picture by the CPU, so it shows whatever the blitter does. The last block that is lit is the last step that was done; `src/gametank/debug/dbg.p8` lists the steps and the colours.

The build is the game with `src/gametank/debug/dbg.p8` in place of `src/gametank/dbg.p8`, which is empty. A new question for a console is a new `dbg.step()` or a line on that screen.

The GameTank's pictures and sound are checked in under `src/gametank/`. To make them again after a change in `tools/gametank/`:

```sh
python3 tools/gametank/make_assets.py
python -c "import sys, runpy; sys.path.insert(0, '.music-deps'); runpy.run_path('tools/gametank/make_sound.py', run_name='__main__')"
```

The first needs only Python; the second reads the MIDI and needs mido, installed as below.

## NES

A version for the NES with the MMC1 mapper is being made on the same game code. It is not part of `make`; releases after 1.1.0 include its image, `rail_gunner.nes`.

```sh
make nes          # build/nes/rail_gunner.nes
```

It needs p8p8 0.8.0 or later: one with the `nesmmc1` target and the library's `nes.on_vblank` and `nes.save`. `make nes` looks in the compiler's library first and stops when they are not there. The image is a 256 KB cartridge with 8 KB of RAM, a battery for the high scores, and its pictures in RAM (CHR RAM); it runs in an NES emulator such as Mesen or a RetroArch core.

The arena is 30 columns wide (40 on the other two). The music is the same song on the two square waves, the triangle and the noise; `src/nes/sound_data.p8` is checked in, and `python3 tools/nes/make_sound.py` makes it again from the MIDI and the X16's effect tables (it reads mido from the wheel in `tools/python`).

`make test-nes` builds `build/nth`, a NES without a window (`tools/nes/nth.cpp`), runs `tests/nes_test.py` in it and compares what that finds with `tests/expected/nes.txt`: the pages, a game in every mode with a floor for its speed, pause, the saved scores, the drones' cells and the music's notes. It needs the C++ compiler and Python 3, and takes about 15 seconds. The tools beside `nth` measure and show more:

```sh
python3 tools/nes/game.py --wave 20            # the speed of a game, and where the time goes
python3 tools/nes/page.py build/nes/title.png  # a picture of a page
python3 tools/nes/drones.py                    # the grid against the game's drones
python3 tools/nes/hear.py                      # the notes played against the MIDI
```

[docs/NES-Version.md](docs/NES-Version.md) lists what differs from the X16 version in play. [proto/nes/README.md](proto/nes/README.md) has how it draws and what was measured.

## SNES

A version for the SNES is being made on the same game code. It is not part of `make`; releases after 1.1.0 include its image, `rail_gunner.sfc`.

```sh
make snes         # build/snes/rail_gunner.sfc
```

It needs p8p8 0.8.0 or later, one with the `snes` target and its `snessave` module. The image is a 32 KB cartridge ("LoROM") with 2 KB of RAM and a battery for the high scores; it runs in a SNES emulator and from a flash cartridge.

It is built with the NES version's directory behind its own (`-srcdirs src:src/snes:src/nes:src/6502`): the pages of text, the HUD and the text routines are the NES version's files, as both pictures are 32 tiles wide. What differs from the NES version:

- The picture is 28 rows of tiles, the game's rows 1 to 28: the HUD's two lines are the first and the last.
- Everything is tiles of the background, the ship and the shots too, in the X16's sixteen colours, with the X16's grid of lines under the arena.
- The sound chip has eight voices, so an effect takes nothing from the song but the drums' noise.
- It plays at full speed: 99% or more of the frames have a tick in every mode at waves 20 and 40 (measured in MAME).
- Fire is B, A or Y.

`src/snes/sound_data.p8` is checked in; `python3 tools/snes/make_sound.py` makes it again (it uses `tools/nes/make_sound.py`, which reads mido from the wheel in `tools/python`).

[docs/SNES-Version.md](docs/SNES-Version.md) lists what differs from the X16 version in play.

`make test-snes` looks at the image's header (`tools/check_image.py`), and runs `tests/snes_test.py` in MAME when MAME is there: the same checks as the NES version's, compared with `tests/expected/snes.txt`, in about two minutes. MAME needs its ROM of the sound chip, `snes/spc700.rom`, in the directory that `SNES_ROMS` names; without MAME or the ROM the target says that those tests were not run. The tools run the image in MAME the same way:

```sh
python3 tools/snes/snes.py shot build/snes/title.png     # a picture of a page
python3 tools/snes/snes.py speed --wave 20 --mode 3      # the speed of a game
python3 tools/snes/hear.py                               # MAME's recording of the sound against the MIDI
```

## Genesis

The Sega Genesis (Mega Drive) port uses the shared game code. Run `make genesis` to build the cartridge image included in releases as of 1.3.0.

```sh
make genesis      # build/genesis/rail_gunner.gen
```

It needs p8p8 0.9.1 or later, which has the `genesis` target (0.9.0's program shows nothing on a console or a MiSTer, though it runs in MAME and RetroArch), and `vasmm68k_mot` and `vlink` on the path: the compiler runs them, and p8p8 does not come with them. The image is a 128 KB cartridge with 8 KB of RAM and a battery for the high scores; it runs in a Genesis emulator and from a flash cartridge.

All of it is Prog8, the routines too that are assembly on the 6502 machines (`src/68000/game_hot.p8`): the version is also there to measure the compiler's 68000 code. [docs/Genesis-Version.md](docs/Genesis-Version.md) lists what differs from the X16 version in play.

`src/genesis/sound_data.p8` is checked in; `python3 tools/genesis/make_sound.py` makes it again.

`make test-genesis` looks at the image's header (`tools/check_image.py`). When [BlastEm](https://www.retrodev.com/blastem/) is there (`blastem`), it runs the image in BlastEm's debugger from power-on into the demo, 20 seconds with a window (`tests/genesis_blastem.py`), and fails when BlastEm reports anything: BlastEm stops a program that uses the picture chip in a way that a console does not allow and MAME lets through. Then it runs `tests/genesis_test.py` in MAME when MAME is there: the same checks as the NES and the SNES version's, compared with `tests/expected/genesis.txt`, in about four minutes. MAME's `genesis` machine needs no ROM file. The tools run the image the same way:

```sh
python3 tools/genesis/genesis.py shot build/genesis/title.png   # a picture of a page
python3 tools/genesis/genesis.py speed --wave 20 --mode 3       # the speed of a game
python3 tools/genesis/profile.py --wave 20                      # where the time goes, by routine
python3 tools/genesis/profile.py --routine video.cell           # one routine's instructions, and their cycles
python3 tools/genesis/hear.py                                   # MAME's recording of the sound against the MIDI
```

The speed of a game varies by several points with what happens in it: `--step 110` to `--step 190` changes the steering, and the mean of a few is what to compare.

## MEGA65

The MEGA65 version needs p8p8 0.10.0 or later, whose library has `mega65_tiles.seen()` and `mega65_audio.release()`. From the source checkout on Linux, with the bundled compiler:

```sh
PATH="$PWD/tools/linux/64tass:$PATH" make PCC="$PWD/tools/linux/p8p8/bin/p8c" mega65
```

The resulting file is `build/mega65/railgunner.prg`. CI requires it for every release. [MEGA65 player guide](docs/MEGA65-Version.md)

## C64

`make c64` builds `build/c64/railgunner64.prg`, the Commodore 64 version, with p8p8 0.9.1 or later. It is made for NTSC machines and also runs on a C128 in C64 mode, where it runs the processor at 2 MHz while the border is drawn. Starting with v1.6.0, releases include it as `railgunner64.prg`; CI requires it for every release. `x64sc build/c64/railgunner64.prg` runs it in [VICE](https://vice-emu.sourceforge.io).

`make test-c64` first runs the game's reading of the keyboard and the joystick (`input.poll()`) in `build/keys` (`tools/c64/keys.cpp`, a 6502 with a model of CIA 1's wiring, built with the C++ compiler), with every position of the joystick and each key, and compares with `tests/expected/c64_input.txt`: VICE's monitor cannot hold a key of the keyboard's matrix, and on a C64 a held joystick selects rows of the keyboard. This part needs no VICE, so CI runs it too. Then it runs the checks of the console versions in VICE, on a C64 (`x64sc`) and on a C128 in C64 mode (`x128 -go64`), without a window, and compares what it finds with `tests/expected/c64.txt`; it needs `x64sc`, `x128` and `c1541` on the path, and takes about five and a half minutes. Without VICE it only builds the program and runs the first part, which is what CI does. `tools/c64/c64.py` runs the program in VICE: `c64.py shot FILE.png` for a picture, `c64.py speed --wave 20` for the speed of a game (`--c128` for the C128), `c64.py run --wav FILE --sid 6581` to record the sound. [C64 player guide](docs/C64-Version.md)

## Picocomputer 6502

`make rp6502` builds `build/rp6502/rail_gunner.rp6502`, the version for the [Picocomputer 6502](https://picocomputer.github.io/): the machine's ROM file, which p8c writes itself (`p8c -target rp6502`, p8p8 0.13.1 or later; `tools/check_library.py rp6502` checks). Copy it to the machine's USB drive and `load` it there, or run it with `rp6502-emu build/rp6502/rail_gunner.rp6502`. The game's code is the same; `src/rp6502/` holds the machine's blocks, and the 65C02 runs the game's 6502 routines (`src/6502/`).

The picture is the X16's 40 by 30 cells in three planes of the machine's video, on a canvas of 320 by 240: the grid's lines, the game's tiles (a font of the program's own) and text (the machine's own font). The cells of the tiles and the text are kept in RAM and the changes written to the machine's extended memory after the wait for each frame. The song and the effects are the host version's, on the eight channels of the machine's sound generator: `tools/rp6502/make_sound.py` makes `src/rp6502/sound_data.p8`. The high scores are `railgunner.sco` and `railgunner.bak` on the machine's `SAVE:` drive, which the machine keeps in `rail_gunner.sav` beside the ROM. [RP6502-Version.md](docs/RP6502-Version.md) is the player's guide: how to run it on a machine and in the emulator. Arrow keys, a gamepad's d-pad or stick move; Space, Z, X or A fires; Enter or Start pauses; Escape, C or Select goes back.

`make test-rp6502` runs the checks of the other versions' tests in `rp6502-emu` (version 0.45 was used) when it and mtools (`mformat`, `mcopy`, for a `.sav` that holds garbage) are on the path, driven by a script on its standard input, and compares with `tests/expected/rp6502.txt`; about a minute. Without the emulator it says so and checks nothing. `python3 tools/rp6502/hear.py` records a game's sound in the emulator and looks for every note of the MIDI's lead and bass at its time and pitch. Every mode runs at full speed in the emulator (an 8 MHz 65C02). On an RP6502 (December 2026) the classic game and higher waves played with no visual faults, the sound and a gamepad worked, and the high scores were saved on `SAVE:`: `rail_gunner.sav` appeared beside the ROM, and the scores were there after a reset. With a gamepad and the USB drive on a small unpowered hub, the drive sometimes gave disk errors and a save failed (the game then says SAVE FAILED and keeps the score): give the hub power, or the drive a port of its own.

## Host

`make host` builds `build/host/rail_gunner`, a program of its own for the computer that p8c runs on, with a window: p8p8's `host` target (`p8c -target host`), which draws, plays and reads controllers through SDL2. It needs a p8c whose library has that target (p8p8 0.11.1 or later; `tools/check_library.py host` checks) and SDL2 (`brew install sdl2`, `sudo apt install clang libsdl2-dev`; on Windows SDL2's development package for Visual C, `SDL2-devel-<version>-VC.zip`, unpacked where `SDL2_DIR` says, `C:\SDL2` when it is not set).  Clang must be on `PATH` (Xcode Command Line Tools on macOS, LLVM and the Visual C++ build environment on Windows). On Windows the program is `build\host\rail_gunner.exe`, and `make` puts `SDL2.dll` beside it. The game's code is the same; `src/host/` holds the host's blocks, and the routines that are assembly on a 6502 come from `src/68000/`, where they are plain Prog8. `tools/host/make_sound.py` makes `src/host/sound_data.p8`.

It has been run on macOS, Linux (Debian 13) and Windows 11, and `make test-host` gives the same on all three (on Windows it needs GNU make and the `py` launcher, and reads the addresses from the linker's map, since a Windows program has no symbols). Arrow keys, a controller's d-pad or stick move; Space, Z or A fires; Enter or Start pauses; Escape, C or Back goes back; closing the window ends the game. The high scores are in the folder that the system has for a program's data (`~/Library/Application Support/p8p8/rail_gunner/` on macOS). Alt and Enter (Command and Enter on a Mac) or F11 changes to the whole screen and back, and `P8P8_HOST_FULLSCREEN=1` starts it that way. `SDL_VIDEODRIVER=dummy` runs it without a window.

The host test compares its expected output as bytes on Windows. Git keeps `tests/expected/host.txt` in LF format even with `core.autocrlf` enabled. CI builds and tests the three desktop packages. [Desktop runtime requirements](docs/Host-Version.md)

## Tests

CI (`.github/workflows/ci.yml`, for every pull request, and the release workflow) runs `sh tools/ci/build.sh`: `make check test` and the offline X16 build, and `make test-nes test-snes test-genesis` (the script names the p8p8 release that it downloads; it fails when the NES, the SNES or the Genesis image is not built, so a release is not made without them; both workflows build the Genesis version's assembler and linker first). CI has no emulator and no console's ROM, so the SNES version is only built there and its header checked; `make test-snes` with MAME, the speed measurements and `tools/snes/hear.py` are for a developer's computer.

`make test` builds both versions, builds `build/gth` from `tools/gametank/gth.cpp` with the C++ compiler (`CXX`, by default `c++`), and runs `tests/gametank_test.py`: the GameTank image runs in `gth`, a GameTank without a window, and what the test finds is compared with `tests/expected/gametank.txt`. It needs Python 3 and takes about 20 seconds. The X16 version is only built.

`gth` reads commands (run frames, hold buttons, read and write memory, save the picture or the two save sectors); the comment at its top lists them. `tools/gametank/gt.py` drives it from Python by the names of the program's variables, and on its own takes a screenshot, measures the speed of a game, or prints where the time of a frame goes:

```sh
python3 tools/gametank/gt.py shot build/wave12.ppm --wave 12 --frames 900
python3 tools/gametank/gt.py speed --wave 20 --mode 1
python3 tools/gametank/gt.py profile --wave 12
```

## Music regeneration

The default build compiles the checked-in `src/cx16/music_data.p8`. To regenerate it and `PUNCH.ZSM` from the supplied MIDI, use Python 3.10 or newer with pip.

```sh
python -m pip install --target .music-deps --no-index --find-links tools/python mido==1.3.3 packaging==26.4
python -c "import sys, runpy; sys.path.insert(0, '.music-deps'); runpy.run_path('arrange_music.py', run_name='__main__')"
```

See [tools/UPSTREAM.md](tools/UPSTREAM.md) for tool origins and license files.
