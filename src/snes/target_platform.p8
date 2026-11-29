; What the build needs for the SNES (-target snes): nothing yet.
;
; The SNES version is built with the NES version's directory behind its own
; (-srcdirs src:src/snes:src/nes): the pages of text, the HUD and text.p8
; are that version's files, as both pictures are 32 tiles wide.

target {
    sub boot() {
    }
}

; The cartridge's name in the header of the ROM (p8p8 0.8.0 and later take it
; from here; before, it is the compiler's own).
snesheader {
    %option force_output
    %asm {{
title = "RAIL GUNNER"
    }}
}
