; What the build needs for the MEGA65 (-target mega65): nothing yet.
;
; The MEGA65 version is built with the 6502's directory behind its own
; (-srcdirs src:src/mega65:src/6502): the 45GS02 runs the 6502 code of the
; game's routines that are assembly (src/6502/game_hot.p8).

target {
    sub boot() {
    }
}
