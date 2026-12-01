# Developer guide

Clone [p8ug/rail-gunner](https://github.com/p8ug/rail-gunner) and use `main` for development or the `v1.1.0` tag to rebuild the stable release. The checkout includes p8p8 0.6.0, its standard library, 64tass 1.60.3243, and the source and generated music assets. Run `build.cmd` from Command Prompt on Windows x64 or `sh build.sh` on Linux x86-64 with glibc 2.38 or later. Both produce `build/RAILGUN.PRG`, the Commander X16 version. With [upstream p8p8 0.8.0](https://github.com/gillham/p8p8/releases/tag/v0.8.0) (the `v1.1.0` tag was built with 0.7.0) and 64tass on the path, `make` builds both versions and `make test` runs the automated GameTank tests. Use [GameTankEmulator](https://github.com/clydeshaffer/GameTankEmulator) to try `build/gametank/rail_gunner.gtr` or the release image. [Build and music regeneration instructions](https://github.com/p8ug/rail-gunner/blob/v1.1.0/BUILD.md)

The game is built for the Commander X16 and for the GameTank from one set of sources in `src/`. What a machine does in its own way is in a module of the same name in `src/cx16/` and in `src/gametank/`; the compiler is given `src` and one of the two (`-srcdirs src:src/cx16`).

| File | Responsibility |
|---|---|
| `rail_gunner.p8` | Entry point |
| `game.p8` | Menus' logic, player, formations, rail hazards, scoring and gameplay updates |
| `life_field.p8` | Shared packed 38 × 21 Conway Life and HighLife board, wave patterns, and incremental generation calculation |
| `scores.p8` | Local score validation and the two-slot table |
| `*/video_platform.p8` | The grid of cells and showing a frame. X16: tile art, VERA setup, two tile maps. GameTank: a map of 3 by 4 pixel cells, drawn by the blitter into two framebuffers |
| `*/screens_platform.p8` | Every page of text and the layout of the HUD (on the GameTank with `pages.p8`) |
| `controls.p8` | Shared action bits for movement, fire, start, quit, and select |
| `*/input_platform.p8` | X16: keyboard and SNES pads. GameTank: the gamepad in port 1 |
| `*/audio_platform.p8`, `*/music_platform.p8` | X16: PSG effects and YM2151 playback. GameTank: the SDK's FM player, with `sfx_data.p8` and `song.bin` |
| `*/storage_platform.p8` | Where the scores are kept. X16: two files. GameTank: the two save sectors of the cartridge's flash |
| `*/target_platform.p8` | Start-up, and on the GameTank which code is in which bank of the cartridge |

Two more versions are being made, and are in the releases after 1.1.0: `src/nes/` for the NES with the MMC1 (`make nes`) and `src/snes/` for the SNES (`make snes`). Both have the arena 30 columns wide (`video.COLUMNS`), and the SNES version is built with the NES version's pages of text and HUD (`-srcdirs src:src/snes:src/nes`). They need p8p8 0.8.0 or later, and have tests of their own: `make test-nes` (no emulator needed) and `make test-snes` (in MAME). [BUILD.md](https://github.com/p8ug/rail-gunner/blob/main/BUILD.md) says how they are built and measured; [NES-Version.md](https://github.com/p8ug/rail-gunner/blob/main/docs/NES-Version.md) and [SNES-Version.md](https://github.com/p8ug/rail-gunner/blob/main/docs/SNES-Version.md) list what differs in play.

For a new port, implement `input.init()`, `input.poll()`, and `input.shutdown()` in its `input_platform.p8` and set `input.CAN_EXIT` for its title screen. Map hardware keys and buttons to the action bits in `src/controls.p8`. Poll once per frame and return every active action together so players can move while holding Fire. The game derives menu presses from changes in that byte.

Draft and stable tags share one release workflow. Each includes the X16 PRG, a 2 MB `rail_gunner.gtr` for the emulator, a `rail_gunner-flash.gtr` for hardware flashing, and runtime and source ZIPs; after 1.1.0 also `rail_gunner.nes` and `rail_gunner.sfc`, without which the workflow fails. Use `vMAJOR.MINOR.PATCH-rcN` for a draft and `vMAJOR.MINOR.PATCH` for a stable release.

On the GameTank the program is a cartridge of 16 KB banks: `-meminfo` (which `make` passes) prints how full the fixed bank and each bank are, and the fixed bank and the 6 KB of RAM are the tight ones. A frame there is about 59,600 cycles, under half of the X16's.

The historical 1.0 sources (commit `e661603`) reproduce `RAILGUN-1.0-REFERENCE.PRG` byte for byte. After edits, run `make test`: it runs the GameTank version in `gth`, a GameTank without a window (`tools/gametank/`), through the menu, a short game in every mode, pause, the demo and saving, and checks the speed of play. `tools/gametank/gt.py` takes screenshots and profiles a game the same way. For a fault that only a console has, `make debug` builds a cartridge that shows how far it got: see `BUILD.md`. The X16 version has no automatic test: test the affected behavior in X16Emu R49. Include keyboard and pad for input changes, and exercise waves 1, 6, and 12 for weapons or collisions. For timing work, measure actual update cycles. The 60 Hz budget at 8 MHz is about 133,333 cycles. Ordinary replays fit, while the synthetic 36-drone cascade can exceed it.

[Contributor guide](https://github.com/p8ug/rail-gunner/blob/main/CONTRIBUTOR.md) · [Agent handoff](https://github.com/p8ug/rail-gunner/blob/main/AGENTS.md) · [Replay evidence](https://github.com/p8ug/rail-gunner/blob/main/REPLAY-RESULTS.md)
