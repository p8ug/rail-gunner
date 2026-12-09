# Developer guide

Clone [p8ug/rail-gunner](https://github.com/p8ug/rail-gunner) and use `main` for development or the `v1.7.0` tag to rebuild the stable release. The checkout includes p8p8 0.11.1, its standard library, 64tass 1.60.3243, and the source and generated music assets. Run `build.cmd` from Command Prompt on Windows x64 or `sh build.sh` on Linux x86-64 with glibc 2.38 or later. Both produce `build/RAILGUN.PRG`, the Commander X16 version. With [upstream p8p8 0.11.1](https://github.com/gillham/p8p8/releases/tag/v0.11.1) and 64tass on the path, `make` builds the X16 and GameTank versions and `make test` runs the automated GameTank tests. Use [GameTankEmulator](https://github.com/clydeshaffer/GameTankEmulator) to try `build/gametank/rail_gunner.gtr` or the release image. [Build and music regeneration instructions](https://github.com/p8ug/rail-gunner/blob/v1.7.0/BUILD.md)

All six platforms build from the shared game code in `src/`. The compiler also searches the directory for the target, such as `src/cx16/` for the X16. The SNES build searches `src/nes/` last to reuse the NES menu pages and HUD.

| File | Responsibility |
|---|---|
| `rail_gunner.p8` | Entry point |
| `game.p8` | Menus' logic, player, formations, rail hazards, scoring and gameplay updates |
| `life_field.p8` | Packed Conway Life and HighLife board (38 × 21 on X16 and GameTank, 28 × 21 on NES and SNES), wave patterns, and incremental generation calculation |
| `scores.p8` | Local score validation and the two-slot table |
| `*/video_platform.p8` | The grid of cells and showing a frame. X16: tile art, VERA setup, two tile maps. GameTank: a map of 3 by 4 pixel cells, drawn by the blitter into two framebuffers |
| `*/screens_platform.p8` | Every page of text and the layout of the HUD (on the GameTank with `pages.p8`) |
| `controls.p8` | Shared action bits for movement, fire, start, quit, and select |
| `*/input_platform.p8` | X16: keyboard and SNES pads. GameTank: the gamepad in port 1 |
| `*/audio_platform.p8`, `*/music_platform.p8` | X16: PSG effects and YM2151 playback. GameTank: the SDK's FM player, with `sfx_data.p8` and `song.bin` |
| `*/storage_platform.p8` | Where the scores are kept. X16: two files. GameTank: the two save sectors of the cartridge's flash |
| `*/target_platform.p8` | Start-up, and on the GameTank which code is in which bank of the cartridge |

With p8p8 0.8.0 and 64tass, run `make nes snes` to build the NES MMC1 and SNES LoROM images. Both use a 30-column arena. Run `make test-nes` for the headless NES gameplay checks. `make test-snes` validates the SNES header and runs gameplay checks when MAME and its sound ROM are available. [Build and test setup](https://github.com/p8ug/rail-gunner/blob/v1.7.0/BUILD.md)

The Sega Genesis port is in `src/genesis/` (`make genesis`, with p8p8 0.9.1 or later and the `vasmm68k_mot` assembler and `vlink` linker). It has the X16's 40 columns and is all Prog8: the game's routines that are assembly on a 6502 are in `src/6502/game_hot.p8`, and in Prog8 in `src/68000/game_hot.p8`. `make test-genesis` validates the image's header, runs the image in BlastEm's debugger when `blastem` is installed (BlastEm stops on uses of the picture chip that MAME allows and a console does not), and runs gameplay checks when MAME is available. [Genesis-Version.md](https://github.com/p8ug/rail-gunner/blob/main/docs/Genesis-Version.md) lists what differs in play.

For a new port, implement `input.init()`, `input.poll()`, and `input.shutdown()` in its `input_platform.p8` and set `input.CAN_EXIT` for its title screen. Map hardware keys and buttons to the action bits in `src/controls.p8`. Poll once per frame and return every active action together so players can move while holding Fire. The game derives menu presses from changes in that byte.

Draft and stable tags share one release workflow. Each release includes the X16 PRG, the GameTank emulator and flash images, the NES, SNES, and Genesis images, the MEGA65 PRG (`railgunner.prg`), the C64 PRG (`railgunner64.prg`), the AnteREPL listing, the runtime and build ZIPs, and `SHA256SUMS`. Use `vMAJOR.MINOR.PATCH-rcN` for a draft and `vMAJOR.MINOR.PATCH` for a stable release.

On the GameTank the program is a cartridge of 16 KB banks: `-meminfo` (which `make` passes) prints how full the fixed bank and each bank are, and the fixed bank and the 6 KB of RAM are the tight ones. A frame there is about 59,600 cycles, under half of the X16's.

The historical 1.0 sources (commit `e661603`) reproduce `RAILGUN-1.0-REFERENCE.PRG` byte for byte. After edits, run `make test`: it runs the GameTank version in `gth`, a GameTank without a window (`tools/gametank/`), through the menu, a short game in every mode, pause, the demo and saving, and checks the speed of play. `tools/gametank/gt.py` takes screenshots and profiles a game the same way. For a fault that only a console has, `make debug` builds a cartridge that shows how far it got: see `BUILD.md`. The X16 version has no automatic test: test the affected behavior in X16Emu R49. Include keyboard and pad for input changes, and exercise waves 1, 6, and 12 for weapons or collisions. For timing work, measure actual update cycles. The 60 Hz budget at 8 MHz is about 133,333 cycles. Ordinary replays fit, while the synthetic 36-drone cascade can exceed it.

[Contributor guide](https://github.com/p8ug/rail-gunner/blob/main/CONTRIBUTOR.md) · [Agent handoff](https://github.com/p8ug/rail-gunner/blob/main/AGENTS.md) · [Replay evidence](https://github.com/p8ug/rail-gunner/blob/main/REPLAY-RESULTS.md)

For MEGA65, use p8p8 0.10.0 or later ([build guide](https://github.com/p8ug/rail-gunner/blob/main/BUILD.md#mega65)). CI builds the MEGA65 PRG. Gillham checked the title and attract demo in Xemu.

The Commodore 64 port is in `src/c64/` (`make c64`). The C64's text screen shows 25 of the arena's 30 rows, with the HUD in the top one, and the picture changes every other tick. On a C128 in C64 mode it runs the processor at 2 MHz while the border is drawn. `make test-c64` checks its keyboard and joystick reading against a model of CIA 1 (CI runs that too) and runs the console checks in VICE on a C64 and a C128. Starting with v1.7.0, releases include it as `railgunner64.prg`. [C64-Version.md](https://github.com/p8ug/rail-gunner/blob/main/docs/C64-Version.md)

A version for the computer that p8c runs on is in `src/host/` (`make host`, with p8p8 0.11.1 or later and SDL2). It is p8p8's `host` target: a program of its own with a window, the X16's 40 by 30 cells, sound, the keyboard and controllers, and high scores saved in the system's folder for a program's data. Like the Genesis version it takes the game's routines from `src/68000/game_hot.p8`. `make test-host` runs the console checks with the program driven by a script instead of the clock, with no window, in about 6 seconds; it gives the same results on macOS, Linux and Windows 11. It is not in CI or the releases yet. [Build guide](https://github.com/p8ug/rail-gunner/blob/main/BUILD.md#host)

CI runs the host test on Linux, Windows, and Apple Silicon macOS. Tagged releases publish a desktop ZIP for each. [Build prerequisites](https://github.com/p8ug/rail-gunner/blob/v1.7.0/BUILD.md#host)
