Rail Gunner 1.3.1 fixes a startup freeze in the Sega Genesis build from 1.3.0. The previous compiler read the VDP data port while it was configured for writes. p8p8 0.9.1 fixes that operation. The new ROM passed the BlastEm startup check and was tested on MiSTer. Original Genesis hardware testing remains pending.

This release rebuilds all five platforms with p8p8 0.9.1. The bundled offline Commander X16 tools use the same compiler version. [Genesis player guide](https://github.com/p8ug/rail-gunner/blob/v1.3.1/docs/Genesis-Version.md)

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
