Rail Gunner 1.3.0 adds Gillham’s Sega Genesis port and speeds up shot collision checks across all five platforms. The Genesis version uses the Commander X16’s 40-column arena and stores high scores in cartridge RAM. Use the D-pad to move, A or B to fire, Start to pause, and C to go back. [Genesis player guide](https://github.com/p8ug/rail-gunner/blob/v1.3.0/docs/Genesis-Version.md)

The Genesis port was tested in MAME and RetroArch. Release CI builds the cartridge and validates its header. The release uses p8p8 0.9.0.

## Downloads

- **RAILGUN.PRG** is the Commander X16 game for a 65C02 at 8 MHz with 512 KB.
- **rail_gunner.gtr** is the 2 MB GameTank cartridge image for GameTankEmulator.
- **rail_gunner-flash.gtr** is the cartridge image prepared for flashing with the GameTank loader.
- **rail_gunner.nes** is the NES game: a 256 KB cartridge with the MMC1 mapper and battery-backed memory, for an emulator or a flash cartridge.
- **rail_gunner.sfc** is the SNES game: a 32 KB LoROM cartridge with battery-backed memory.
- **rail_gunner.gen** is the 128 KiB Sega Genesis cartridge image with battery-backed saves.
- The runtime ZIP contains all five platforms' binaries and the player and build guides. The build ZIP contains the source and the offline X16 tools. The GameTank build uses upstream p8p8 with the GameTank target.
- **SHA256SUMS** lists the hashes of all downloads.

[Player guide](https://github.com/p8ug/rail-gunner/wiki/Player-Guide) · [Developer guide](https://github.com/p8ug/rail-gunner/wiki/Developer-Guide)
