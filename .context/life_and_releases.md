# Life playfields and release handoff

## Gameplay and memory constraints

- Conway Life is B3/S23. HighLife also has B6. `src/life_field.p8`
  stores the two-dimensional board in screen coordinates. Columns 0 and
  39 and rows 3 and 25 are zero padding for the playable 38 × 21 habitat.
  Rule 30 and Rule 110 use the separate row-projection code in `game.p8`.
- The Life modes seed the third-lowest row and spawn the ship on row 26.
  The opening population is the hit target. An empty board also advances
  the wave, and natural deaths award neither points nor pods. A shot
  modifies the current board and invalidates its row and the adjacent rows
  in the pending generation.
- Calculation is spread across frames. The board changes at the end of
  the warning interval. Keep the living tile visible after an overlapping
  gameplay object moves or expires.
- On X16, the frame staging tiles and shades use the first 2,400 bytes of
  RAM bank 1. The renderer saves and restores the incoming bank and clears
  tile sentinels on initialization. Keep the rest of the program and BSS
  below the I/O window at $9f00. The assembler checks this boundary.
- On GameTank, keep `lifeField` in the GAME overlay with `game` and
  `video` so per-frame calls stay in the same bank. Monitor the 16 KiB
  overlay and the 59,659-cycle frame budget when changing wave layouts or
  the board update. Confirm both framebuffers render the same live cells.

## Validation and packaging

- Run `make check test` with upstream p8p8 0.9.0 and 64tass on the path,
  and `make test-nes test-snes`: `sh tools/ci/build.sh` is what a release runs.
  Use X16Emu R49 at 8 MHz and 512 KB and upstream GameTankEmulator for play
  checks. Exercise row 24, starts at waves 1, 6, and 12, both side walls,
  shot damage while a generation is pending, and natural extinction.
  Check a two-generation blinker, four-generation glider, and the
  twelve-generation HighLife replication before increasing seed density.
- GitHub Actions builds the tagged source, tests GameTank, compares the
  offline Linux X16 binary against the upstream-toolchain X16 build, and
  packages both targets. `vMAJOR.MINOR.PATCH-rcN` creates a draft.
  `vMAJOR.MINOR.PATCH` creates a stable release.
- Every release from 1.1.0 includes `RAILGUN.PRG`, `rail_gunner.gtr` for
  the emulator, `rail_gunner-flash.gtr` for gtld, runtime and source ZIPs,
  and `SHA256SUMS`; after 1.1.0 also `rail_gunner.nes` and
  `rail_gunner.sfc`, and the workflow fails when one is missing. Keep the two cartridge variants distinct.
- Update the tracked guide copies under `docs/wiki/` and sync edited
  pages to the separate `p8ug/rail-gunner.wiki` repository after verifying
  the release downloads.
