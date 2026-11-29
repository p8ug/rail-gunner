; What the build needs for the NES: the program is a cartridge with the MMC1
; (-target nesmmc1).
;
; The main program is the cartridge's last bank of 16 KB, which is always
; there: the library, the video and the text block, and what the vertical
; blank calls (blank.write()).  Everything else is in banks that are brought
; in while their code runs: the game and the HUD in one, the pages of text
; in another.
;
; A call out of a bank changes banks twice, which the game's fifty calls of
; video.cell() in a tick cannot pay for: the blocks in banks have %option
; overlay_data and the video and the text block %option overlay_safe, which
; makes those calls plain ones, with the caller's bank still there (so a
; string of a bank can be handed to them).  Those two must never choose a
; bank.

%overlay 1, game, hot, lifeField, screens
%overlay 2, pages

target {
    sub boot() {
    }
}
