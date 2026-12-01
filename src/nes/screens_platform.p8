; Rail Gunner screens for the NES, and for the SNES, which is built with
; this file: 32 by 30 tiles, of which a television
; shows 28 columns and 28 rows for certain.
;
; The pages of text are in the pages block, in another bank of the cartridge
; (pages.p8).  This block is with the game: it passes the game's requests
; on, and it draws the HUD's two lines, above and below the arena:
;
;   row 1    SCORE 000000000 WAVE  00001 ^3
;   row 28   CHAIN 1 POWER =====   AMMO 40
;
; Labels are blue and numbers white, which is why they begin at even
; columns: text.p8 says how text gets its colour.  A number is formatted and
; drawn only when it is another one than the last time, and the score is
; counted up from what was shown.
%import text
%import pages
%import video_platform

screens {
    %option overlay_data

    const ubyte HUD_TOP = 1
    const ubyte HUD_BOTTOM = 28
    const ubyte AMMO_AT = 22
    const ubyte AMMO_WIDTH = 9

    bool all                        ; the arena was drawn anew: every number is to be drawn
    long shownPoints
    uword shownWave
    ubyte shownShips, shownCombo, shownMarks

    sub title() {
        pages.title()
    }

    sub titleValues() {
        pages.titleValues()
    }

    sub hudLabels() {
        text.tint(2, HUD_TOP, 6, text.BLUE)
        text.tint(18, HUD_TOP, 4, text.BLUE)
        text.tint(2, HUD_BOTTOM, 6, text.BLUE)
        text.tint(10, HUD_BOTTOM, 6, text.BLUE)
        text.tint(AMMO_AT, HUD_BOTTOM, 10, text.YELLOW)
        text.at(2, HUD_TOP, "SCORE")
        text.at(18, HUD_TOP, "WAVE")
        text.tile(29, HUD_TOP, video.SHIP, text.ART_WHITE)
        text.at(2, HUD_BOTTOM, "CHAIN")
        text.at(10, HUD_BOTTOM, "POWER")
        if game.demoMode {
            text.at(AMMO_AT, HUD_BOTTOM, "DEMO")
        }
        all = true
    }

    sub drawHud() {
        if all {
            shownPoints = game.points
            text.score(8, HUD_TOP, shownPoints)
        } else if game.points != shownPoints {
            long more = game.points - shownPoints
            shownPoints = game.points
            if more > 0 and more < 10000 {
                text.scoreAdd(8, HUD_TOP, lsw(more))
            } else {
                text.score(8, HUD_TOP, shownPoints)
            }
        }
        if all or game.wave != shownWave {
            shownWave = game.wave
            text.digits(23, HUD_TOP, shownWave, 5)
        }
        if all or game.ships != shownShips {
            shownShips = game.ships
            text.digits(30, HUD_TOP, shownShips as uword, 1)
        }
        if all or game.combo != shownCombo {
            shownCombo = game.combo
            text.digits(8, HUD_BOTTOM, shownCombo as uword, 1)
        }
        if all or game.chargeMarks != shownMarks {
            shownMarks = game.chargeMarks
            if shownMarks == game.CHARGE_MARKS {
                text.at(16, HUD_BOTTOM, "READY")
            } else {
                ubyte i
                video.textAt(16, HUD_BOTTOM)
                for i in 0 to game.CHARGE_MARKS - 1 {
                    if i < shownMarks {
                        video.textOut('=')
                    } else {
                        video.textOut('-')
                    }
                }
            }
        }
        all = false
    }

    sub drawAmmo() {
        if game.ammoMode == game.AMMO_UNLIMITED or game.demoMode {
            return
        }
        ; a number after the label, or words in place of both
        if game.ammo != 0 {
            text.line(AMMO_AT, HUD_BOTTOM, "AMMO", AMMO_WIDTH)
            text.digits(AMMO_AT + 5, HUD_BOTTOM, game.ammo as uword, 2)
        } else if game.ammoMode == game.AMMO_SLOWDOWN {
            text.line(AMMO_AT, HUD_BOTTOM, "SLOW FIRE", AMMO_WIDTH)
        } else if game.ammoMode == game.AMMO_PACKS {
            if game.refillX != 0 {
                text.line(AMMO_AT, HUD_BOTTOM, "GET PACK", AMMO_WIDTH)
            } else {
                text.line(AMMO_AT, HUD_BOTTOM, "GET POD", AMMO_WIDTH)
            }
        } else {
            text.line(AMMO_AT, HUD_BOTTOM, "RELOADING", AMMO_WIDTH)
        }
    }

    sub waveBanner(ubyte shade) {
        pages.waveBanner(shade)
    }

    ; A sign over the arena as it stands: the game draws the arena anew
    ; afterwards.
    sub paused() {
        video.sign(11, 13, 10, 3)
        text.at(11, 13, "          ")
        text.at(11, 14, "  PAUSED  ")
        text.at(11, 15, "          ")
    }

    sub results() {
        pages.results()
    }

    sub continuePrompt() {
        pages.continuePrompt()
    }

    sub initialsPage() {
        pages.initialsPage()
    }

    sub initialsLetters(ubyte slot) {
        pages.initialsLetters(slot)
    }

    sub saveFailed() {
        pages.saveFailed()
    }
}
