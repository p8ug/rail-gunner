; What the build needs for the Commodore 64 (-target c64): nothing yet.
;
; The C64 version is built with the 6502's directory behind its own
; (-srcdirs src:src/c64:src/6502): the game's routines that are assembly are
; src/6502/game_hot.p8.  BASIC's ROM is switched out (p8p8's c64 target), so
; the program has the RAM up to $cfe0; video_platform.p8 has the picture at
; $c000 to $cfff.

target {
    sub boot() {
    }
}
