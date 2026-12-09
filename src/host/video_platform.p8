; Rail Gunner video for the host (p8p8's host_tiles): the arena, and how text
; gets to the screen (the pages and the HUD themselves are
; src/host/screens_platform.p8).
;
; The picture is 40 by 30 cells of 8 by 8 pixels, the X16's, in host_tiles'
; two layers over a black backdrop, as the X16 has them:
;
; - Layer 1 is everything that is drawn: the arena's cells, the game's tiles
;   (128 to 165, the same numbers here) and text, the library's font from
;   tile FONT (a character c is tile FONT + c).
; - Layer 0 is the X16 version's grid of lines under the arena, drawn by
;   showGrid() and emptied by blackout(); where a cell of layer 1 is empty,
;   the grid shows.
;
; host_tiles keeps the cells itself and shows them only when the frame is
; shown (host.wait_frame() in vsync(), host.present()), so a tick that erases
; what moves and draws it again is never seen half done, and a cell that is
; put as it already is costs nothing.  So the game draws everything as on the
; X16: the drones too (DRAWS_DRONES is false), every tick.
;
; A tile is a byte a pixel: 255 is the colour of its cell (one of the X16's
; sixteen, which are the palette's first sixteen here), others are a colour
; of their own: the grid's lines are colour GRID_COLOUR, a blast's middle is
; white and orange.
;
; blackout() makes the picture the backdrop alone (host_tiles.visible) until
; present() or showGrid(): a page is not seen while it is drawn.
%import host
%import host_tiles

video {
    const ubyte SHIP = 128
    const ubyte GRID_CELL = 129
    const ubyte GRID_RIGHT = 130
    const ubyte GRID_BOTTOM = 131
    const ubyte PULSE = 132
    const ubyte SHARD = 133
    const ubyte TRAIN = 134
    const ubyte PATROL = 135
    const ubyte ARMORED = 136
    const ubyte BOLT = 137
    const ubyte CELL = 138
    const ubyte POD_WAKING = 139
    const ubyte POD_ARMED = 140
    const ubyte RAIL = 141
    const ubyte BAR = 142
    const ubyte BURST = 143
    const ubyte GRID_CORNER = 144
    const ubyte GUN_RIGHT = 145
    const ubyte GUN_UP = 146
    const ubyte RAIL_POD_SEED = 147
    const ubyte RAIL_SHOT_RIGHT = 148
    const ubyte RAIL_SHOT_UP = 149
    const ubyte RAIL_CHARGE = 150
    const ubyte IMPACT_FLASH = 151
    const ubyte IMPACT_SMOKE = 152
    const ubyte IMPACT_FRAGMENT = 153
    const ubyte TRAIN_FLAP = 154
    const ubyte SHIP_WARNING = 155
    const ubyte AMMO_PACK = 156
    const ubyte RESERVE_PACK = 157
    const ubyte BLAST_MIDDLE = 160      ; a blast's own tiles: 160 to 165
    const ubyte LAST_TILE = 165
    const ubyte BORDER_COLOR = 2
    const ubyte COLUMNS = 40            ; the grid's width, which is the arena's
    const bool DRAWS_DRONES = false     ; the game draws the drones: game.drawObjects()
    const bool SHOTS_ARE_SPRITES = false    ; the pulses and the bolts are cells of the grid
    const bool HALF_PICTURES = false       ; a picture every tick (the C64 draws one every other tick)

    const ubyte TOP = 3                 ; the rows of the grid that are cells: 3 to 27
    const ubyte ROWS = 25
    const ubyte PICTURE_ROWS = 30
    const ubyte BLASTS = 36             ; one for every drone
    const ubyte EMPTY = $ff             ; in a blast's table: a cell that is left as it is
    const uword FONT = 256              ; the font's tiles: 256 to 511
    const ubyte GRID_COLOUR = 16        ; the palette's colour of the grid's lines
    const ubyte WHITE = 1               ; and of a blast's middle
    const ubyte ORANGE = 8

    bool buffering                      ; set by the game for a tick; not needed here
    bool dark                           ; the picture is off: blackout() to present() or showGrid()
    ubyte[64] pixels                    ; a tile, as it is made
    ubyte[BLASTS] blastX
    ubyte[BLASTS] blastY
    ubyte[BLASTS] blastLife             ; ticks left of its flash; 0 is a free place
    ubyte blastsLive                    ; how many of them flash: mostly none

    ; the X16 version's tiles 128 to 157, a bit for a pixel
    ubyte[240] art = [
        $00,$10,$38,$38,$7c,$7c,$54,$28,
        $ff,$80,$80,$80,$80,$80,$80,$80,
        $80,$80,$80,$80,$80,$80,$80,$80,
        $ff,$00,$00,$00,$00,$00,$00,$00,
        $18,$3c,$3c,$3c,$18,$18,$08,$00,
        $00,$08,$14,$2a,$54,$28,$10,$00,
        $24,$42,$db,$ff,$7e,$7e,$66,$18,
        $18,$3c,$7e,$db,$ff,$42,$a5,$00,
        $7e,$db,$ff,$3c,$3c,$ff,$db,$7e,
        $00,$00,$24,$18,$18,$24,$00,$00,
        $00,$18,$24,$5a,$5a,$24,$18,$00,
        $00,$18,$3c,$5a,$66,$3c,$18,$00,
        $00,$18,$3c,$7e,$66,$7e,$24,$00,
        $24,$24,$24,$24,$24,$24,$24,$24,
        $00,$00,$00,$ff,$ff,$00,$00,$00,
        $81,$24,$5a,$18,$18,$5a,$24,$81,
        $80,$00,$00,$00,$00,$00,$00,$00,
        $00,$70,$f0,$fe,$fe,$f0,$70,$00,
        $00,$18,$18,$18,$7e,$ff,$ff,$00,
        $00,$7e,$42,$5a,$42,$24,$18,$00,
        $00,$08,$1c,$7e,$7e,$1c,$08,$00,
        $00,$18,$3c,$7e,$3c,$18,$18,$00,
        $00,$66,$66,$3c,$3c,$18,$18,$00,
        $81,$5a,$3c,$ff,$ff,$3c,$5a,$81,
        $00,$42,$00,$18,$18,$00,$42,$00,
        $00,$00,$20,$18,$18,$04,$00,$00,
        $00,$24,$5a,$7e,$3c,$3c,$24,$18,
        $c3,$91,$38,$38,$7c,$7c,$d5,$eb,
        $00,$7e,$42,$5a,$7e,$5a,$42,$7e,
        $00,$18,$18,$7e,$7e,$18,$18,$00
    ]
    ; A blast's own tiles, 160 to 165: its middle (two rows here: what is
    ; lit, and what of that is orange and not white), a cloud for its
    ; sides, and its four corners, round.
    ubyte[56] blastArt = [
        $3c,$7e,$ff,$ff,$ff,$ff,$7e,$3c,
        $3c,$7e,$e7,$c3,$c3,$e7,$7e,$3c,
        $6e,$fb,$df,$7f,$fe,$fb,$df,$76,
        $00,$07,$1f,$3d,$3f,$77,$7f,$7f,
        $00,$e0,$f8,$bc,$fc,$ee,$fe,$fe,
        $7f,$7f,$77,$3f,$3d,$1f,$07,$00,
        $fe,$fe,$ee,$fc,$bc,$f8,$e0,$00
    ]
    ; The X16's sixteen colours (its colour 5 as the X16 version sets it),
    ; red, green and blue, then the grid's: the X16's grid colour at 60%.
    ubyte[51] shades = [
        $00,$00,$00,  $ff,$ff,$ff,  $88,$00,$00,  $aa,$ff,$ee,
        $cc,$44,$cc,  $cc,$cc,$66,  $00,$00,$aa,  $ee,$ee,$77,
        $dd,$88,$55,  $66,$44,$00,  $ff,$77,$77,  $33,$33,$33,
        $77,$77,$77,  $aa,$ff,$66,  $00,$88,$ff,  $bb,$bb,$bb,
        $7a,$7a,$3d
    ]
    ; What is in a blast's nine cells, row by row: a tile, 0 for an empty
    ; cell, or EMPTY.
    ubyte[9] ball = [162, 161, 163,  161, 160, 161,  164, 161, 165]
    ubyte[9] thins = [0, 152, 0,  152, 151, 152,  0, 152, 0]        ; the tick in which the corners go
    ubyte[9] sparks = [EMPTY, 152, EMPTY,  152, 151, 152,  EMPTY, 152, EMPTY]
    ubyte[9] gone = [0, 0, 0,  0, 0, 0,  0, 0, 0]

    sub init() {
        ubyte code, r, c
        host_tiles.init(40, PICTURE_ROWS)
        host_tiles.backdrop(0)
        host.load_palette(0, 17, &shades)
        host_tiles.font(FONT)
        for code in 128 to LAST_TILE {
            if code == 158 or code == 159 {
                continue
            }
            for r in 0 to 7 {
                ubyte bits = tileBits(code, r)
                ubyte more = 0
                if code == BLAST_MIDDLE {
                    more = blastArt[8 + r]
                }
                for c in 0 to 7 {
                    ubyte pixel = 0
                    if bits & ($80 >> c) != 0 {
                        pixel = 255
                        if code == GRID_CELL or code == GRID_RIGHT or code == GRID_BOTTOM or code == GRID_CORNER {
                            pixel = GRID_COLOUR
                        } else if code == BLAST_MIDDLE {
                            pixel = WHITE
                            if more & ($80 >> c) != 0 {
                                pixel = ORANGE
                            }
                        }
                    }
                    pixels[r * 8 + c] = pixel
                }
            }
            host_tiles.load(code, &pixels, 1)
        }
        clearBlasts()
        blackout()
    }

    ; A row of a tile's picture, a bit for a pixel.
    sub tileBits(ubyte code, ubyte r) -> ubyte {
        if code < 158 {
            return art[((code - 128) as uword) * 8 + r]
        }
        if code == BLAST_MIDDLE {
            return blastArt[r]
        }
        return blastArt[(code - 159) * 8 + r]
    }

    sub close() {
    }

    sub setup() {
    }

    ; ---------------------------------------------------------------- pages

    ; A black page.  The picture is off until present() or showGrid().
    sub blackout() {
        host_tiles.visible(false)
        dark = true
        host_tiles.clear(0)
        host_tiles.clear(1)
    }

    sub clear() {
        blackout()
    }

    sub wipeText() {
    }

    sub showText() {
    }

    sub prepareArena() {
    }

    ; The arena that the game drew, in view, with the X16's grid of lines
    ; under it on layer 0: a cell of the grid in columns 1 to 38 of rows 4 to
    ; 26, its right edge in column 39, its bottom edge in row 27.
    sub showGrid() {
        ubyte x, y
        for y in 4 to 27 {
            for x in 1 to COLUMNS - 1 {
                ubyte tile = GRID_CELL
                if y == 27 {
                    tile = GRID_BOTTOM
                    if x == COLUMNS - 1 {
                        tile = GRID_CORNER
                    }
                } else if x == COLUMNS - 1 {
                    tile = GRID_RIGHT
                }
                host_tiles.put(0, x, y, tile, GRID_COLOUR)
            }
        }
        show()
    }

    sub show() {
        if dark {
            host_tiles.visible(true)
            dark = false
        }
    }

    sub flushCells() {
    }

    ; After vsync(): a page that was drawn is seen, from the next frame on.
    ; (host.wait_frame() in vsync() shows what changed; host.present() here
    ; would show it twice, and waits for the display.)
    sub present() {
        show()
    }

    ; Show the picture, look at the window's events, and wait for the next
    ; 60th of a second.
    sub vsync() {
        host.wait_frame()
    }

    sub enemyTile(ubyte role) -> ubyte {
        if role == 3 {
            return SHARD
        }
        return TRAIN + role
    }

    sub drawDrones() {
    }

    sub drawShots() {
    }

    ; ---------------------------------------------------------------- the arena

    ; Put a tile in a shade (a colour of the X16 version) in a cell.  A tile
    ; below 128 is a character of the X16's text: the empty cell here.
    sub cell(ubyte x, ubyte y, ubyte tile, ubyte shade) {
        if y < TOP or y >= TOP + ROWS {
            return
        }
        if tile < 128 {
            host_tiles.put(1, x, y, 0, 0)
        } else {
            host_tiles.put(1, x, y, tile, shade & 15)
        }
    }

    ; Erase a cell: the grid under it shows again.
    sub background(ubyte x, ubyte y) {
        if y >= TOP and y < TOP + ROWS {
            host_tiles.put(1, x, y, 0, 0)
        }
    }

    ; ---------------------------------------------------------------- text
    ; Text is drawn into the same cells of layer 1, at a column and a row of
    ; the picture's 40 by 30, in a shade, and is seen at the next frame.

    ; A tile or a character in a shade: for a page, where cell() is for the
    ; arena.
    sub glyph(ubyte x, ubyte y, ubyte tile, ubyte shade) {
        if tile >= 128 and tile <= LAST_TILE {
            host_tiles.put(1, x, y, tile, shade)
        } else {
            host_tiles.put(1, x, y, FONT + tile, shade)
        }
    }

    sub caption(ubyte x, ubyte y, ubyte shade, str message) {
        ubyte i = 0
        while message[i] != 0 {
            host_tiles.put(1, x + i, y, FONT + message[i], shade)
            i++
        }
    }

    ubyte[10] number
    ubyte[10] shownScore            ; the digits that score() drew last
    uword[5] decimalPlace = [1, 10, 100, 1000, 10000]
    long[9] scorePlaces = [100000000, 10000000, 1000000, 100000, 10000, 1000, 100, 10, 1]

    ; The last count digits of a number.
    sub digits(ubyte x, ubyte y, ubyte shade, uword value, ubyte count) {
        ubyte place = 5
        ubyte position = 0
        repeat 5 {
            place--
            uword divisor = decimalPlace[place]
            ubyte digit = '0'
            while value >= divisor {
                value -= divisor
                digit++
            }
            if place < count {
                number[position] = digit
                position++
            }
        }
        number[position] = 0
        caption(x, y, shade, &number)
    }

    ; The nine digits of a score.
    sub scoreDigits(ubyte x, ubyte y, ubyte shade, long value) {
        ubyte place
        for place in 0 to 8 {
            long divisor = scorePlaces[place]
            ubyte digit = '0'
            while value >= divisor {
                value -= divisor
                digit++
            }
            shownScore[place] = digit
        }
        shownScore[9] = 0
        caption(x, y, shade, &shownScore)
    }

    ; The score that scoreDigits() drew last, and this much more: the digits
    ; are counted up, which is far less work than dividing the new score,
    ; and only those that changed are drawn.
    sub scoreAdd(ubyte x, ubyte y, ubyte shade, uword more) {
        ubyte place = 5
        ubyte first = 8
        repeat 5 {
            place--
            uword divisor = decimalPlace[place]
            while more >= divisor {
                more -= divisor
                ubyte position = 8 - place
                repeat {
                    shownScore[position]++
                    if shownScore[position] <= '9' or position == 0 {
                        break
                    }
                    shownScore[position] = '0'
                    position--
                }
                if position < first {
                    first = position
                }
            }
        }
        caption(x + first, y, shade, &shownScore + first)
    }

    ; A sign of text is about to be drawn over the arena, in these columns
    ; and rows: what is there goes, the grid's lines too, until showGrid()
    ; shows the arena anew.
    sub sign(ubyte column, ubyte row, ubyte width, ubyte height) {
        host_tiles.fill(0, column, row, width, height, 0, 0)
        host_tiles.fill(1, column, row, width, height, 0, 0)
    }

    ; ---------------------------------------------------------------- blasts
    ; As in the NES version: a blast is in its three by three cells for ten
    ; ticks, and the blasts themselves are kept.  It is a ball with a white
    ; middle and round corners for six ticks, then sparks without the
    ; corners for four.

    sub clearBlasts() {
        ubyte i
        blastsLive = 0
        for i in 0 to BLASTS - 1 {
            blastLife[i] = 0
        }
    }

    ; A blast around a cell.
    sub stampBlast(ubyte x, ubyte y) {
        ubyte i
        for i in 0 to BLASTS - 1 {
            if blastLife[i] == 0 {
                blastX[i] = x
                blastY[i] = y
                blastLife[i] = 11       ; ten visible ticks, then one to clear
                blastsLive++
                return
            }
        }
        ; more blasts than can be shown: this one does not flash
    }

    ; Draw the blasts' cells, and count the blasts down when advance.
    sub drawBlasts(bool advance) {
        ubyte i
        if blastsLive == 0 {
            return
        }
        if advance {
            ; the blasts that are over leave empty cells; one that still
            ; lasts draws over them again below
            for i in 0 to BLASTS - 1 {
                if blastLife[i] != 0 {
                    blastLife[i]--
                    if blastLife[i] == 0 {
                        blastsLive--
                        blastCells(i, &gone)
                    }
                }
            }
        }
        ; the blasts that thin out first, the new ones over them: where two
        ; meet, the ball is what is seen
        for i in 0 to BLASTS - 1 {
            ubyte left = blastLife[i]
            if left == 4 {
                blastCells(i, &thins)
            } else if left != 0 and left < 4 {
                blastCells(i, &sparks)
            }
        }
        for i in 0 to BLASTS - 1 {
            if blastLife[i] >= 5 {
                blastCells(i, &ball)
            }
        }
    }

    ; The cells of a blast, inside the arena, from a table of nine.
    sub blastCells(ubyte blast, ^^ubyte table) {
        ubyte x, y
        ubyte middleX = blastX[blast]
        ubyte middleY = blastY[blast]
        for y in middleY - 1 to middleY + 1 {
            if y < 4 or y > 26 {
                continue
            }
            for x in middleX - 1 to middleX + 1 {
                if x < 1 or x > COLUMNS - 2 {
                    continue
                }
                ubyte code = table[(y + 1 - middleY) * 3 + (x + 1 - middleX)]
                if code == EMPTY {
                    continue
                }
                if code == 0 {
                    host_tiles.put(1, x, y, 0, 0)
                } else {
                    host_tiles.put(1, x, y, code, 8)
                }
            }
        }
    }
}
