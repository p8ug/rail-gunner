Rail Gunner 1.2.0 adds NES and SNES ports by Gillham alongside the Commander X16 and GameTank versions. Both new ports use a 30-column arena and save high scores to battery-backed cartridge RAM. [NES player guide](https://github.com/p8ug/rail-gunner/blob/v1.2.0/docs/NES-Version.md) · [SNES player guide](https://github.com/p8ug/rail-gunner/blob/v1.2.0/docs/SNES-Version.md)

In Conway Life and HighLife, the opening formation now spans the playfield. Blinkers oscillate, gliders travel, and later HighLife waves introduce a replicator. Shots change the live board. The bottom two rows stay clear of cellular growth. Rule 30 and Rule 110 still grow downward.

On X16, use the cursor keys to steer and hold Space to fire. The build also accepts the numeric keypad and preserves brief key presses. On GameTank, use the D-pad and either A or B. On the NES, use the D-pad and A or B; on the SNES, the D-pad and B, A or Y.

The release builds with upstream p8p8 0.8.0. The X16 version was tested in X16Emu R49 and the GameTank regression suite exercised all five modes. The NES version has a regression suite of its own; the SNES version's runs in MAME. Both were played in RetroArch and on a MiSTer, and neither has run on an original console.

## Downloads

- **RAILGUN.PRG** is the Commander X16 game for a 65C02 at 8 MHz with 512 KB.
- **rail_gunner.gtr** is the 2 MB GameTank cartridge image for GameTankEmulator.
- **rail_gunner-flash.gtr** is the cartridge image prepared for flashing with the GameTank loader.
- **rail_gunner.nes** is the NES game: a 256 KB cartridge with the MMC1 mapper and battery-backed memory, for an emulator or a flash cartridge.
- **rail_gunner.sfc** is the SNES game: a 32 KB LoROM cartridge with battery-backed memory.
- The runtime ZIP contains all four platforms' binaries and the player and build guides. The build ZIP contains the source and the offline X16 tools. The GameTank build uses upstream p8p8 with the GameTank target.
- **SHA256SUMS** lists the hashes of all downloads.

[Player guide](https://github.com/p8ug/rail-gunner/wiki/Player-Guide) · [Developer guide](https://github.com/p8ug/rail-gunner/wiki/Developer-Guide)
