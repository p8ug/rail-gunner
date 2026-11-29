; What the build needs for the NES: the program is a cartridge with the MMC1
; (-target nesmmc1).
;
; The main program is the cartridge's last bank of 16 KB, which is always
; there: the library, the video block, and what the vertical blank calls
; (blank.write()).  The game is in a bank of its own, brought in while its
; code runs.  A call out of a bank changes banks twice, which the game's
; fifty calls of video.cell() in a tick cannot pay for: the game's blocks
; have %option overlay_data and the video block %option overlay_safe, which
; makes those calls plain ones.  The video block must never choose a bank.

%overlay 1, game, lifeField

target {
    sub boot() {
    }
}
