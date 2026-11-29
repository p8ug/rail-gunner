; What the build needs for the Genesis (-target genesis): the cartridge's
; name in its header.
;
; The Genesis version is built with one more directory behind its own
; (-srcdirs src:src/genesis:src/68000): src/68000 has the game's routines
; that are assembly on a 6502, in Prog8.

target {
    sub boot() {
    }
}

genesisheader {
    %option force_output
    %asm {{
p8_genesis_title macro
            dc.b    "RAIL GUNNER"
            endm
    }}
}
