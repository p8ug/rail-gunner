# Player guide

Download [RAILGUN.PRG for Commander X16](https://github.com/p8ug/rail-gunner/releases/download/v1.7.0/RAILGUN.PRG). On the Commander X16, put it on writable storage so the local leaderboard can save.

```basic
LOAD"RAILGUN.PRG",8,1
RUN
```

For X16Emu R49, run this from the directory containing the PRG. The game targets a 65C02 at 8 MHz with 512 KB.

```sh
x16emu -c02 -mhz 8 -ram 512 -joy1 -prg RAILGUN.PRG -run -scale 2
```

| Action | X16 keyboard | SNES pad on X16 |
|---|---|---|
| Move or navigate options | Arrows | D-pad |
| Fire or open the selected menu item | Space | B |
| Pause or resume | Enter | Start |
| Return, or quit from the title screen | Esc | Select |

For GameTank, download [rail_gunner.gtr](https://github.com/p8ug/rail-gunner/releases/download/v1.7.0/rail_gunner.gtr) and open it in [GameTankEmulator](https://github.com/clydeshaffer/GameTankEmulator). On original hardware use [rail_gunner-flash.gtr](https://github.com/p8ug/rail-gunner/releases/download/v1.7.0/rail_gunner-flash.gtr) with the GameTank loader (`gtld`) and plug a gamepad into port 1. The D-pad moves, A or B fires and opens a menu item, Start pauses, and C goes back. High scores save to the cartridge. The first save slot moved in 1.6.1. When upgrading, an older table may load from the second slot, or the leaderboard may be empty.

On NES and SNES, open the cartridge image in an emulator for that system. Both versions save high scores to cartridge RAM. Keep the emulator’s save file between sessions.

| Platform and download | Move | Fire or select | Pause | Go back |
|---|---|---|---|---|
| [NES MMC1 image](https://github.com/p8ug/rail-gunner/releases/download/v1.7.0/rail_gunner.nes) | D-pad | A or B | Start | Select |
| [SNES LoROM image](https://github.com/p8ug/rail-gunner/releases/download/v1.7.0/rail_gunner.sfc) | D-pad | B, A, or Y | Start | Select |

The NES and SNES arenas have 28 playable columns. Trains reach the rails sooner, and Rule 30 and Rule 110 grow 11 cells across. [NES player notes](https://github.com/p8ug/rail-gunner/blob/v1.7.0/docs/NES-Version.md) · [SNES player notes](https://github.com/p8ug/rail-gunner/blob/v1.7.0/docs/SNES-Version.md)

Open [rail_gunner.gen](https://github.com/p8ug/rail-gunner/releases/download/v1.7.0/rail_gunner.gen) in a Sega Genesis emulator. Move with the D-pad, fire with A or B, pause with Start, and go back with C. High scores save to cartridge RAM. [Genesis player guide](https://github.com/p8ug/rail-gunner/blob/v1.7.0/docs/Genesis-Version.md)

For MEGA65, download [railgunner.prg](https://github.com/p8ug/rail-gunner/releases/download/v1.7.0/railgunner.prg). Use a joystick in port 2 or the cursor keys. Space, Z, or X fires. Return pauses and C or RUN/STOP goes back. [MEGA65 player guide](https://github.com/p8ug/rail-gunner/blob/v1.7.0/docs/MEGA65-Version.md)

For the Commodore 64, or a C128 in C64 mode, download [railgunner64.prg](https://github.com/p8ug/rail-gunner/releases/download/v1.7.0/railgunner64.prg). Copy it to a disk and type `LOAD "RAILGUNNER64*",8` and `RUN`. [C64 player guide](https://github.com/p8ug/rail-gunner/blob/v1.7.0/docs/C64-Version.md) Use a joystick in port 2 or the cursor keys. Space or Z fires. Return pauses and C or RUN/STOP goes back.

On the X16, the four dedicated cursor keys move the ship. On the numeric keypad, 8 moves up, 2 down, 4 left, and 6 right. On the X16 the other movement aliases are 1 for up, grave for down, Left Ctrl for left, and 2 for right. Hold Fire for auto-fire. You start with one gun, get two side guns at wave 6, and add the center gun at wave 12. The outward gun cannot fire off the grid.

- **Classic** sends butterfly trains and other moving enemies.
- **Conway Life and HighLife** start with a blinker and a glider across the playfield. Later waves add more patterns, including a replicator in HighLife. Shots remove individual cells and affect the next generation. Destroy as many cells as the opening formation contains or empty the board to advance. A white ship outline warns of a pending birth on your square.
- **Rule 30 and Rule 110** grow stationary enemy rows downward. All four cellular modes keep rows 25 and 26 clear of growth. Rail guns and enemy shots can still reach those rows.
- Orange drones detonate in a 3×3 area. Step back before shooting one. Five fresh green pods prepare a **Power Shot** that destroys armor and planted pods in one hit.
- **Ammo** starts at **Unlimited**. **Slowdown** slows sustained fire. **Auto-reload** pauses at empty. **Ammo Packs** uses green pods and yellow reserve pickups to refill the full 40-volley magazine.
- Under **X Shots**, **Shootable** lets rounds destroy the red pod shots and falling charges. **Unbreakable** increases the challenge.
- Rail guns flash before firing. A rail shot can plant a pod. A mature pod turns red and is dangerous to stand on. Its eventual falling charge is lethal on contact.

Use **Starting Wave** to practice later layouts. The local top five includes all modes, starting waves, and option choices. [Detailed rules and music credits](https://github.com/p8ug/rail-gunner/blob/main/README.md)

## AnteREPL terminal edition

Install App::AnteREPL 0.03, download [rail-gunner.bperl](https://github.com/p8ug/rail-gunner/releases/download/v1.7.0/rail-gunner.bperl), and enter `LOAD rail-gunner.bperl` followed by `RUN`.

## Desktop edition

Download the desktop ZIP for Windows x86-64, Linux x86-64, or Apple Silicon macOS. [Downloads](https://github.com/p8ug/rail-gunner/releases/tag/v1.7.0) · [Setup and controls](https://github.com/p8ug/rail-gunner/blob/v1.7.0/docs/Host-Version.md)
