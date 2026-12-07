Rail Gunner 1.6.0 adds Gillham’s Commodore 64 port for NTSC systems, including the C128 in C64 mode. It supports keyboard controls and a joystick in port 2, uses SID music and effects, and saves high scores to a writable disk in drive 8. The build now uses p8p8 0.10.0, which updates the GameTank cartridge bank switch.

## Downloads

- **rail-gunner.bperl** loads with `LOAD rail-gunner.bperl` and `RUN` in AnteREPL 0.03.
- **RAILGUN.PRG** is the Commander X16 game for a 65C02 at 8 MHz with 512 KB.
- **rail_gunner.gtr** is the 2 MB GameTank cartridge image for GameTankEmulator.
- **rail_gunner-flash.gtr** is the cartridge image prepared for flashing with the GameTank loader.
- **rail_gunner.nes** is the NES game: a 256 KB cartridge with the MMC1 mapper and battery-backed memory, for an emulator or a flash cartridge.
- **rail_gunner.sfc** is the SNES game: a 32 KB LoROM cartridge with battery-backed memory.
- **rail_gunner.gen** is the 128 KiB Sega Genesis cartridge image with battery-backed saves.
- **railgunner.prg** is the MEGA65 build. [MEGA65 player guide](https://github.com/p8ug/rail-gunner/blob/v1.6.0/docs/MEGA65-Version.md)
- **railgunner64.prg** is the Commodore 64 build. Copy it to disk and enter `LOAD "RAILGUNNER64*",8` followed by `RUN`. [C64 player guide](https://github.com/p8ug/rail-gunner/blob/v1.6.0/docs/C64-Version.md)
- The runtime ZIP contains the binaries for all seven native platforms, the AnteREPL listing, and the player and build guides. The build ZIP contains the source and the offline X16 tools. The GameTank build uses upstream p8p8 with the GameTank target.
- **SHA256SUMS** lists the hashes of all downloads.

[Player guide](https://github.com/p8ug/rail-gunner/wiki/Player-Guide) · [Developer guide](https://github.com/p8ug/rail-gunner/wiki/Developer-Guide)
