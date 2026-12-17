; What the build needs for the Picocomputer 6502 (-target rp6502): nothing yet.
;
; The Picocomputer version is built with the 6502's directory behind its own
; (-srcdirs src:src/rp6502:src/6502): its 65C02 runs the 6502 code of the
; game's routines that are assembly (src/6502/game_hot.p8).
;
; What the machine keeps in its extended memory (XRAM), by block:
;   $0000-$27ff  video: the three planes' cells, the font, the palettes
;   $fd00-$fd47  input: the keyboard's 32 bytes, the gamepads' 40
;   $fe00-$fe3f  audio: the sound generator's eight channels
;   $ff00-$ff2f  video: the three planes' configurations
target {
    sub boot() {
    }
}
