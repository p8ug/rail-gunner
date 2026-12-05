# Rail Gunner on MEGA65

Download `railgunner65.prg` from the [release page](https://github.com/p8ug/rail-gunner/releases) and open it with `xmega65 -prg railgunner65.prg`. Release 1.4.0 named it `railgunner.prg`; later releases use that name for the C64 version. The port uses a 40 × 30 grid with music and effects arranged for the MEGA65’s four SIDs.

| Action | Keyboard | Joystick in port 2 |
|---|---|---|
| Move | Cursor keys | Stick |
| Fire or select | Space, Z, or X | Fire button |
| Pause | Return | |
| Go back | C or RUN/STOP | |

The game is designed to save scores to `railgunner.sco` and `railgunner.bak` on a writable disk in drive 8. The title screen and attract demo were tested in Xemu in NTSC mode. Save and reload and physical MEGA65 testing are pending.
