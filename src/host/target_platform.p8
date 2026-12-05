; What the build needs for the host (-target host, p8p8's machine for games on
; the computer p8c runs on, through SDL2 today): the window's title.
;
; The host version is built with the Prog8 routines of the game's hot spots
; behind its own directory (-srcdirs src:src/host:src/68000): there is no
; 6502 here, and those routines are plain Prog8, the same as the Genesis's.
%import host

target {
    sub boot() {
        host.title("Rail Gunner")
    }
}
