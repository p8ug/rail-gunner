; Rail Gunner screens for the Commodore 64: the MEGA65 version's pages of
; 40 by 30 cells, with the same keys: space, Z or the joystick's button
; fires and chooses, C or RUN/STOP goes back, RETURN pauses.  The C64 shows
; 25 rows of them, 3 to 27 (video.TOP): the arena's, and the pages are
; within them.
;
; The HUD is one line in the arena's top row (HUD_ROW), in place of its bar,
; where nothing moves: the other versions have two lines, above and below
; the arena, and the C64 has no rows for them.  From the left: the score,
; W and the wave, a ship and the lives, x and the chain, the power shot's
; marks (or READY), and the ammo (or DEMO).  A number is formatted and
; drawn only when it is another one than the last time, and the score is
; counted up from what was shown.
%import video_platform
%import scores

screens {
    const ubyte HUD_ROW = video.TOP
    bool all                        ; the arena was drawn anew: every number is to be drawn
    long shownPoints
    uword shownWave
    ubyte shownShips, shownCombo, shownMarks

    sub title() {
        video.clear()
        video.caption(3, 3, 3, "RAIL GUNNER")
        if game.menuPage == game.SCORES_MENU {
            video.caption(3, 6, 7, "HIGH SCORES")
            video.caption(3, 8, 15, "LOCAL TOP FIVE")
            video.caption(3, 9, 15, "ALL MODES AND STARTING WAVES")
            video.caption(3, 10, 15, "ALL AMMO AND X SHOT SETTINGS")
            leaderboard(12)
            video.caption(3, 24, 15, "C / RUN-STOP  BACK")
            return
        }
        if game.menuPage == game.HELP_MENU {
            video.caption(3, 5, 7, "CONTROLS & CREDITS")
            video.caption(3, 7, 15, "CURSOR KEYS / JOYSTICK  MOVE")
            video.caption(3, 8, 15, "SPACE / Z / JOYSTICK BUTTON  FIRE")
            video.caption(3, 9, 15, "RETURN  PAUSE")
            video.caption(3, 10, 15, "C / RUN-STOP  RETURN TO TITLE")
            video.caption(3, 13, 7, "RAIL GUNS FLASH BEFORE FIRING.")
            video.caption(3, 14, 7, "PLANTED PODS BLOCK SHOTS.")
            video.caption(3, 15, 7, "VOLATILE DRONES BLAST NEARBY CELLS.")
            video.caption(3, 16, 7, "YELLOW GHOSTS MARK INCOMING CELLS.")
            video.caption(3, 17, 7, "FLY UNDER CELLULAR DRONES TO FIRE.")
            video.caption(3, 18, 13, "FIVE GREEN PODS CHARGE ONE VOLLEY.")
            video.caption(3, 19, 15, "IT BREAKS ARMOR AND PODS IN ONE HIT.")
            video.caption(3, 20, 15, "AMMO PACKS: FLASHING POD OR + RESERVE")
            video.caption(3, 21, 15, "SHOOT RED XS IN SHOOTABLE MODE.")
            video.caption(3, 23, 3, "MUSIC: PUNCH YOUR WAY THROUGH")
            video.caption(3, 24, 15, "BY NORTHIVANASTAN / CC0 1.0")
            video.caption(3, 27, 15, "C / RUN-STOP  BACK")
            return
        }
        ; the cast: ship, shot, train, patrol, armored drone, cell and rail pod
        video.glyph(4, 5, video.SHIP, 1)
        video.glyph(8, 5, video.PULSE, 7)
        video.glyph(13, 5, video.TRAIN, 3)
        video.glyph(17, 5, video.PATROL, 8)
        video.glyph(21, 5, video.ARMORED, 2)
        video.glyph(27, 5, video.CELL, 13)
        video.glyph(32, 5, video.RAIL_POD_SEED, 3)
        ubyte row
        for row in 0 to game.HELP_MENU {
            video.caption(6, 8 + row * 2, 1, menuLabels[row])
        }
        video.caption(3, 26, 15, "UP/DOWN  SELECT   LEFT/RIGHT  CHANGE")
        video.caption(3, 27, 15, "SPACE    OPEN")
        titleValues()
    }

    ; Pad menu values so changing a choice overwrites the whole previous line.
    str[] menuLabels = ["PLAY", "MODE", "STARTING WAVE", "AMMO", "X SHOTS", "HIGH SCORES", "CONTROLS & CREDITS"]
    str[] modeNames = [
        "CLASSIC    ", "CONWAY LIFE", "HIGHLIFE   ", "RULE 30    ", "RULE 110   "
    ]
    str[] modeHelp = [
        "BUTTERFLY TRAINS SWEEP THE GRID.     ",
        "THREE NEIGHBORS CREATE A CELL.       ",
        "LIFE WITH BIRTHS AT THREE OR SIX.    ",
        "IRREGULAR PATTERNS GROW DOWNWARD.    ",
        "REPEATING PATTERNS GROW DOWNWARD.    "
    ]
    str[] ammoNames = ["UNLIMITED  ", "SLOWDOWN   ", "AUTO-RELOAD", "AMMO PACKS "]
    str[] ammoHelp = [
        "AMMO  FULL SPEED WHILE YOU HOLD FIRE ",
        "AMMO  SLOWS. RELEASE FIRE TO RECOVER ",
        "AMMO  STOPS TO RELOAD. PODS REFILL   ",
        "AMMO  FOLLOW FLASHING PODS TO REFILL "
    ]

    sub titleValues() {
        ubyte row
        for row in 0 to game.HELP_MENU {
            video.glyph(4, 8 + row * 2, ' ', 7)
        }
        video.glyph(4, 8 + game.menuFocus * 2, video.PULSE, 7)
        video.caption(21, 10, 7, modeNames[game.mode])
        video.caption(3, 22, 15, modeHelp[game.mode])
        video.digits(21, 12, 7, game.selectedWave, 5)
        video.caption(21, 14, 7, ammoNames[game.ammoMode])
        video.caption(3, 23, 15, ammoHelp[game.ammoMode])
        if game.shootableX {
            video.caption(21, 16, 7, "SHOOTABLE  ")
        } else {
            video.caption(21, 16, 7, "UNBREAKABLE")
        }
    }

    sub leaderboard(ubyte row) {
        ubyte i
        for i in 0 to 4 {
            video.glyph(4, row, '1' + i, 14)
            video.glyph(7, row, scores.first[i], 1)
            video.glyph(8, row, scores.second[i], 1)
            video.glyph(9, row, scores.third[i], 1)
            video.scoreDigits(13, row, 3, scores.points[i])
            row++
        }
    }

    ; The labels of the HUD, around a newly drawn arena.
    sub hudLabels() {
        ubyte x
        for x in 0 to video.COLUMNS - 1 {
            video.glyph(x, HUD_ROW, ' ', 0)        ; (the bar goes)
        }
        video.caption(11, HUD_ROW, 14, "W")
        video.glyph(18, HUD_ROW, video.SHIP, 14)
        video.caption(21, HUD_ROW, 14, "X")
        if game.demoMode {
            video.caption(35, HUD_ROW, 3, "DEMO")
        }
        all = true
    }

    sub drawHud() {
        ubyte i
        if all {
            shownPoints = game.points
            video.scoreDigits(1, HUD_ROW, 1, shownPoints)
        } else if game.points != shownPoints {
            long more = game.points - shownPoints
            shownPoints = game.points
            if more > 0 and more < 10000 {
                video.scoreAdd(1, HUD_ROW, 1, lsw(more))
            } else {
                video.scoreDigits(1, HUD_ROW, 1, shownPoints)
            }
        }
        if all or game.wave != shownWave {
            shownWave = game.wave
            video.digits(12, HUD_ROW, 1, shownWave, 5)
        }
        if all or game.ships != shownShips {
            shownShips = game.ships
            video.digits(19, HUD_ROW, 3, shownShips as uword, 1)
        }
        if all or game.combo != shownCombo {
            shownCombo = game.combo
            video.digits(22, HUD_ROW, 7, shownCombo as uword, 1)
        }
        if all or game.chargeMarks != shownMarks {
            shownMarks = game.chargeMarks
            if shownMarks == game.CHARGE_MARKS {
                video.caption(24, HUD_ROW, 13, "READY")
            } else {
                for i in 0 to game.CHARGE_MARKS - 1 {
                    ubyte shade = 11
                    if i < shownMarks {
                        shade = 13
                    }
                    video.glyph(24 + i, HUD_ROW, video.BAR, shade)
                }
            }
        }
        all = false
    }

    sub drawAmmo() {
        if game.ammoMode == game.AMMO_UNLIMITED or game.demoMode {
            return
        } else if game.ammo == 0 and game.ammoMode == game.AMMO_SLOWDOWN {
            video.caption(30, HUD_ROW, 7, "SLOW FIRE")
        } else if game.ammo == 0 and game.ammoMode == game.AMMO_PACKS {
            if game.refillX != 0 {
                video.caption(30, HUD_ROW, 7, "GET PACK ")
            } else {
                video.caption(30, HUD_ROW, 8, "GET POD  ")
            }
        } else if game.ammo == 0 {
            video.caption(30, HUD_ROW, 8, "RELOADING")
        } else {
            ubyte shade = 1
            if game.ammo <= 8 {
                shade = 7
            }
            video.digits(30, HUD_ROW, shade, game.ammo as uword, 2)
            video.caption(32, HUD_ROW, 1, "       ")
        }
    }

    sub waveBanner(ubyte shade) {
        video.caption(16, 14, shade, "WAVE ")
        video.digits(21, 14, shade, game.wave, 5)
        video.caption(15, 16, shade, "GET READY")
    }

    ; A sign over the arena as it stands: the game draws the arena anew
    ; afterwards.
    sub paused() {
        video.sign(14, 13, 12, 3)
        video.caption(17, 14, 7, "PAUSED")
    }

    sub results() {
        video.clear()
        video.caption(3, 3, 10, "REACTOR LOST")
        video.caption(3, 5, 14, "FINAL SCORE")
        video.scoreDigits(16, 5, 1, game.points)
    }

    sub continuePrompt() {
        video.caption(3, 25, 7, "PRESS SPACE OR FIRE TO CONTINUE")
    }

    sub initialsPage() {
        video.caption(3, 9, 7, "NEW HIGH SCORE")
        video.caption(3, 15, 15, "UP / DOWN TO CHANGE LETTER")
        video.caption(3, 16, 15, "LEFT / RIGHT TO CHOOSE SLOT")
        video.caption(3, 17, 15, "SPACE SAVE.  C SKIP.")
    }

    ; The three letters, with the one that is being changed marked.
    sub initialsLetters(ubyte slot) {
        ubyte i
        for i in 0 to 2 {
            ubyte shade = 14
            if i == slot {
                shade = 7
            }
            video.glyph(4 + i * 2, 12, game.letters[i], shade)
        }
    }

    ; While the scores are written (storage.write): the drive takes a second
    ; or more, and no button is read meanwhile.  saveFailed() writes over it.
    sub saving() {
        video.caption(3, 20, 10, "SAVING...")
    }

    sub saveFailed() {
        video.caption(3, 20, 10, "SAVE FAILED. SCORE KEPT IN RAM.")
    }
}
