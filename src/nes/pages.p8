; Rail Gunner's pages of text for the NES: the title page with its menu, the
; high scores, the help, and what comes after a game.
;
; A page is 28 columns from column 2, in rows 1 to 28.  It is drawn with the
; picture off and is seen with the next frame; what changes on it afterwards
; goes through the vertical blank, and only the characters that are other
; ones (the video block sees to both).  Rows are paired for their colour, 0
; with 1 and so on: text.p8.
%import text
%import scores
%import video_platform

pages {
    %option overlay_data

    const ubyte LEFT = 2
    const ubyte WIDTH = 28
    const ubyte MENU_TOP = 8        ; the menu: a row and an empty one for each entry
    const ubyte LABELS = 4
    const ubyte VALUES = 18
    const ubyte VALUE_WIDTH = 11

    str[] menuLabels = ["PLAY", "MODE", "STARTING WAVE", "AMMO", "X SHOTS", "HIGH SCORES", "CONTROLS & CREDITS"]
    str[] modeNames = ["CLASSIC", "CONWAY LIFE", "HIGHLIFE", "RULE 30", "RULE 110"]
    str[] modeHelp = [
        "BUTTERFLY TRAINS SWEEP GRID",
        "THREE NEIGHBORS MAKE A CELL",
        "LIFE WITH BIRTHS AT 3 OR 6",
        "IRREGULAR PATTERNS GROW DOWN",
        "REPEATING PATTERNS GROW DOWN"
    ]
    str[] ammoNames = ["UNLIMITED", "SLOWDOWN", "AUTO-RELOAD", "AMMO PACKS"]
    str[] ammoHelp = [
        "FULL SPEED WHILE FIRE HELD",
        "SLOWS. RELEASE TO RECOVER",
        "STOPS TO RELOAD. PODS REFILL",
        "FLASHING PODS REFILL AMMO"
    ]

    sub title() {
        video.blackout()
        if game.menuPage == game.SCORES_MENU {
            text.tint(LEFT, 2, WIDTH, text.BLUE)
            text.tint(LEFT, 4, WIDTH, text.GREY)
            text.tint(LEFT, 6, WIDTH, text.GREY)
            text.tint(LEFT, 26, WIDTH, text.GREY)
            text.at(LEFT, 2, "HIGH SCORES")
            text.at(LEFT, 5, "LOCAL TOP FIVE")
            text.at(LEFT, 6, "ALL MODES AND SETTINGS")
            leaderboard(10)
            text.at(LEFT, 26, "A  BACK")
            return
        }
        if game.menuPage == game.HELP_MENU {
            ubyte row
            text.tint(LEFT, 2, WIDTH, text.YELLOW)
            for row in 8 to 12 step 2 {
                text.tint(LEFT, row, WIDTH, text.GREY)
            }
            text.tint(LEFT, 20, WIDTH, text.BLUE)
            text.tint(LEFT, 22, WIDTH, text.BLUE)
            text.tint(LEFT, 26, WIDTH, text.GREY)
            text.at(LEFT, 2, "CONTROLS & CREDITS")
            text.at(LEFT, 4, "D-PAD   MOVE")
            text.at(LEFT, 5, "A / B   FIRE")
            text.at(LEFT, 6, "START   PAUSE")
            text.at(LEFT, 7, "SELECT  RETURN TO TITLE")
            text.at(LEFT, 9, "RAIL GUNS FLASH BEFORE FIRE.")
            text.at(LEFT, 10, "PLANTED PODS BLOCK SHOTS.")
            text.at(LEFT, 11, "VOLATILE DRONES BLAST NEARBY")
            text.at(LEFT, 12, "GHOSTS MARK NEW CELLS.")
            text.at(LEFT, 13, "FIRE FROM UNDER CELL DRONES.")
            text.at(LEFT, 15, "5 GREEN PODS CHARGE A VOLLEY")
            text.at(LEFT, 16, "IT BREAKS ARMOR AND PODS.")
            text.at(LEFT, 17, "AMMO PACKS: FLASHING POD, +")
            text.at(LEFT, 18, "SHOOT XS IF SHOOTABLE.")
            text.at(LEFT, 21, "MUSIC:PUNCH YOUR WAY THROUGH")
            text.at(LEFT, 22, "BY NORTHIVANASTAN / CC0 1.0")
            text.at(LEFT, 26, "A  BACK")
            return
        }
        text.tint(LEFT, 2, WIDTH, text.BLUE)
        text.at(LEFT, 2, "RAIL GUNNER")
        ; the cast, as on the X16's title page: ship, shot, train, patrol,
        ; armored drone, cell and rail pod
        text.tile(3, 5, video.SHIP, text.ART_WHITE)
        text.tile(7, 5, video.PULSE, text.ART_WHITE)
        text.tile(11, 5, video.TRAIN, text.ART_GREEN)
        text.tile(15, 5, video.PATROL, text.ART_ORANGE)
        text.tile(19, 5, video.ARMORED, text.ART_ORANGE)
        text.tile(23, 5, video.CELL, text.ART_GREEN)
        text.tile(27, 5, video.RAIL_POD_SEED, text.ART_GREEN)
        ubyte entry
        for entry in 0 to game.HELP_MENU {
            text.at(LABELS, MENU_TOP + entry * 2, menuLabels[entry])
        }
        for entry in game.MODE_MENU to game.X_SHOTS_MENU {
            text.tint(VALUES, MENU_TOP + entry * 2, VALUE_WIDTH + 1, text.YELLOW)
        }
        text.tint(LEFT, 22, WIDTH, text.GREY)
        text.tint(LEFT, 26, WIDTH, text.BLUE)
        text.at(LEFT, 26, "UP/DOWN PICK  LEFT/RIGHT SET")
        text.at(LEFT, 27, "A OPEN")
        titleValues()
    }

    sub titleValues() {
        ubyte entry
        for entry in 0 to game.HELP_MENU {
            ubyte mark = ' '
            if entry == game.menuFocus {
                mark = '>'
            }
            text.glyph(LEFT, MENU_TOP + entry * 2, mark)
        }
        text.line(VALUES, MENU_TOP + 2, modeNames[game.mode], VALUE_WIDTH)
        text.digits(VALUES, MENU_TOP + 4, game.selectedWave, 5)
        text.line(VALUES, MENU_TOP + 6, ammoNames[game.ammoMode], VALUE_WIDTH)
        if game.shootableX {
            text.line(VALUES, MENU_TOP + 8, "SHOOTABLE", VALUE_WIDTH)
        } else {
            text.line(VALUES, MENU_TOP + 8, "UNBREAKABLE", VALUE_WIDTH)
        }
        text.line(LEFT, 22, modeHelp[game.mode], WIDTH)
        text.line(LEFT, 23, ammoHelp[game.ammoMode], WIDTH)
    }

    sub leaderboard(ubyte row) {
        ubyte i
        for i in 0 to 4 {
            text.tint(12, row, 10, text.YELLOW)
            text.glyph(4, row, '1' + i)
            text.glyph(7, row, scores.first[i])
            text.glyph(8, row, scores.second[i])
            text.glyph(9, row, scores.third[i])
            text.score(12, row, scores.points[i])
            row += 2
        }
    }

    ; "GET READY" flashes: its colour is one of the grey set's, changed.
    sub waveBanner(ubyte shade) {
        text.tint(11, 14, 10, text.GREY)
        if shade == 7 {
            video.ppuPoke($3f, $0d, $28)
        } else {
            video.ppuPoke($3f, $0d, $18)
        }
        text.at(11, 12, "WAVE")
        text.digits(16, 12, game.wave, 5)
        text.at(11, 15, "GET READY")
    }

    sub results() {
        video.blackout()
        text.tint(LEFT, 4, WIDTH, text.BLUE)
        text.tint(16, 8, 10, text.YELLOW)
        text.at(LEFT, 4, "REACTOR LOST")
        text.at(LEFT, 8, "FINAL SCORE")
        text.score(16, 8, game.points)
    }

    sub continuePrompt() {
        text.tint(LEFT, 26, WIDTH, text.YELLOW)
        text.at(LEFT, 26, "PRESS A TO CONTINUE")
    }

    sub initialsPage() {
        text.tint(LEFT, 12, WIDTH, text.YELLOW)
        text.tint(LEFT, 20, WIDTH, text.GREY)
        text.tint(LEFT, 22, WIDTH, text.GREY)
        text.at(LEFT, 12, "NEW HIGH SCORE")
        text.at(LEFT, 20, "UP / DOWN     CHANGE LETTER")
        text.at(LEFT, 21, "LEFT / RIGHT  CHOOSE SLOT")
        text.at(LEFT, 22, "A SAVE   SELECT SKIP")
    }

    ; The three letters, with the one that is being changed marked.
    sub initialsLetters(ubyte slot) {
        ubyte i
        for i in 0 to 2 {
            ubyte mark = ' '
            if i == slot {
                mark = '^'
            }
            text.glyph(4 + i * 2, 15, game.letters[i])
            text.glyph(4 + i * 2, 16, mark)
        }
    }

    sub saveFailed() {
        text.tint(LEFT, 18, WIDTH, text.YELLOW)
        text.at(LEFT, 18, "SAVE FAILED. SCORE NOT KEPT.")
    }
}
