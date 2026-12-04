; Rail Gunner video for the MEGA65: the arena, and how text gets to the
; screen (the pages and the HUD themselves are src/mega65/screens_platform.p8).
;
; The picture is 40 by 30 cells of 8 by 8 pixels, the X16's (mega65_tiles,
; with the borders moved out for the five rows more than the KERNAL's 25).
; Its cells are kept in RAM as the picture chip has them, two bytes of
; screen RAM and two of colour RAM a cell (`screen` and `colours`, rows of
; 80 bytes): everything that is drawn, text too, is written there, and of
; each row the cells from the first that changed to the last are noted.
; present(), after the wait for the frame, sends those with the DMA
; controller, so a tick that erases what moves and draws it again is not
; seen half done.  The drones are not erased and drawn in every tick:
; drawDrones() writes only those that changed (video.DRAWS_DRONES).
;
; A tile is a full colour character: a byte a pixel.  Its pixels of 255 are
; the colour of its cell (colour RAM: one of the X16's sixteen, which are
; the palette's first sixteen here), others are a colour of their own: the
; grid's lines are colour 16, a blast's middle is white and orange.  The
; MEGA65 has no layer under the arena for the X16's grid of lines, so every
; tile is there five times: as it is, and with the lines of a cell of the
; grid (above and to the left), of its bottom edge (above), of its right
; edge (to the left) and of its corner (a dot): lines().  An empty cell is
; tile EMPTY_TILE, which has nothing but those lines.  Characters
; of the machine's font (text) are cells of their own: screen codes, in a
; colour.
;
; The 6502's routines of the game (src/6502/game_hot.p8) erase a cell by
; jumping to background() with its column in A and its row in Y: X and Y
; are kept.

%import syslib
%import mega65_tiles
%import mega65_palette
%import mega65_dma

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
    const bool DRAWS_DRONES = true      ; drawDrones() draws the drones, and only those that changed
    const bool SHOTS_ARE_SPRITES = false    ; the pulses and the bolts are cells of the grid
    const bool HALF_PICTURES = false       ; a picture every tick (the C64 draws one every other tick)

    const ubyte TOP = 3                 ; the rows of the grid that are cells: 3 to 27
    const ubyte ROWS = 25
    const ubyte PICTURE_ROWS = 30
    const ubyte BLASTS = 36             ; one for every drone
    const ubyte EMPTY = $ff             ; in a blast's table: a cell that is left as it is
    const ubyte NONE = 255
    const ubyte VARIANT = 64            ; tile n + 64 * lines(): tile n with the grid's lines
    const ubyte EMPTY_TILE = 63         ; nothing but the lines
    const ubyte GRID_COLOUR = 16        ; the palette's colour of the grid's lines
    const ubyte WHITE = 1               ; and of a blast's middle
    const ubyte ORANGE = 8
    const uword BLANK = 32              ; a cell's screen word: a space of the font

    bool buffering                      ; set by the game for a tick; not needed here
    bool dark                           ; the picture is off: blackout() to present() or showGrid()
    ubyte lastFrame
    uword screen                        ; the picture's cells: 30 rows of 80 bytes
    uword colours                       ; and their colours, as the colour RAM has them
    uword[PICTURE_ROWS] rowAt           ; where a row begins in both
    ; what of a row changed and is not sent yet: its first and its last
    ; column.  A row without changes has NONE as its first and 0 as its last.
    ubyte[PICTURE_ROWS] rowFirst
    ubyte[PICTURE_ROWS] rowLast
    ; the drones as drawDrones() drew them last: a slot's cell, and what it
    ; put there (its screen word and its colour), 0 for a slot that is not drawn
    ubyte[36] droneX
    ubyte[36] droneY
    uword[36] droneWord
    ubyte[36] droneShade
    uword[36] droneAt                   ; where its cell is in the two maps
    ; a drone that is not a train: its tile and shade by its kind
    ubyte[4] kindTile = [TRAIN, PATROL, ARMORED, SHARD]
    ubyte[4] kindShade = [2, 8, 2, 15]
    ubyte[BLASTS] blastX
    ubyte[BLASTS] blastY
    ubyte[BLASTS] blastLife             ; ticks left of its flash; 0 is a free place
    ubyte blastsLive                    ; how many of them flash: mostly none
    ubyte[64] pixels                    ; a tile, as it is made
    ubyte[64] shaped                    ; and with lines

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
        screen = memory("screen", 2400, 0)
        colours = memory("colours", 2400, 0)
        for r in 0 to PICTURE_ROWS - 1 {
            rowAt[r] = (r as uword) * 80
        }
        mega65.screen_off()
        dark = true
        mega65_tiles.init(40, PICTURE_ROWS)
        c64.EXTCOL = 0
        c64.BGCOL0 = 0
        mega65_palette.load(0, 17, &shades)
        ; every tile as it is, and with each of the four kinds of the grid's lines
        for code in 128 to LAST_TILE + 1 {
            if code == 158 or code == 159 {
                continue
            }
            ubyte index = code - 128
            if code > LAST_TILE {
                index = EMPTY_TILE
            }
            for r in 0 to 7 {
                ubyte bits = 0
                ubyte more = 0
                if code <= LAST_TILE {
                    bits = tileBits(code, r)
                }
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
            ubyte variant
            for variant in 0 to 4 {
                for r in 0 to 63 {
                    shaped[r] = pixels[r]
                }
                if variant == 1 or variant == 2 {
                    for r in 0 to 7 {
                        if shaped[r] == 0 {
                            shaped[r] = GRID_COLOUR         ; the line above
                        }
                    }
                }
                if variant == 1 or variant == 3 {
                    for r in 0 to 7 {
                        if shaped[r * 8] == 0 {
                            shaped[r * 8] = GRID_COLOUR     ; the line to the left
                        }
                    }
                }
                if variant == 4 and shaped[0] == 0 {
                    shaped[0] = GRID_COLOUR                 ; the corner's dot
                }
                mega65_tiles.load(index + (variant as uword) * VARIANT, &shaped, 1)
            }
        }
        clearBlasts()
        lastFrame = mega65.FRAMECOUNT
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

    ; ---------------------------------------------------------------- cells

    ; The X16's grid of lines under a cell, as which of the tiles' variants:
    ; 0 none, 1 a cell of the grid (lines above and to the left), 2 its bottom
    ; edge (above), 3 its right edge (to the left), 4 its corner (a dot).  The
    ; grid's cells are columns 1 to 38 of rows 4 to 26.
    sub lines(ubyte x, ubyte y) -> ubyte {
        if x < 1 or y < 4 or y > 27 {
            return 0
        }
        if y == 27 {
            if x == COLUMNS - 1 {
                return 4
            }
            return 2
        }
        if x == COLUMNS - 1 {
            return 3
        }
        return 1
    }

    ; What an empty cell of the arena shows: the grid's lines, or nothing.
    sub emptyWord(ubyte x, ubyte y) -> uword {
        ubyte variant = lines(x, y)
        if variant == 0 {
            return BLANK
        }
        return mega65_tiles.FIRST_CHARACTER + EMPTY_TILE + (variant as uword) * VARIANT
    }

    ; A tile's screen word in a cell of the arena: with the grid's lines under it.
    sub tileWord(ubyte x, ubyte y, ubyte code) -> uword {
        return mega65_tiles.FIRST_CHARACTER + code - 128 + (lines(x, y) as uword) * VARIANT
    }

    ; Write a cell's screen word and colour, and note it for present().
    sub put(ubyte x, ubyte y, uword value, ubyte shade) {
        uword at = rowAt[y] + (x << 1)
        pokew(screen + at, value)
        @(colours + at) = 0
        @(colours + at + 1) = shade
        if x < rowFirst[y] {
            rowFirst[y] = x
        }
        if x > rowLast[y] {
            rowLast[y] = x
        }
    }

    ; ---------------------------------------------------------------- pages

    ; A black page.  The picture is off until present() or showGrid().
    sub blackout() {
        ubyte i
        uword at
        if not dark {
            mega65.screen_off()
            dark = true
        }
        for at in 0 to 2398 step 2 {
            pokew(screen + at, BLANK)
            pokew(colours + at, 0)
        }
        for i in 0 to PICTURE_ROWS - 1 {
            rowFirst[i] = 0
            rowLast[i] = COLUMNS - 1
        }
        for i in 0 to 35 {
            droneWord[i] = 0
        }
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

    ; The arena that the game drew, in view, with the grid's lines in the
    ; cells that are empty.
    sub showGrid() {
        ubyte x, y
        for y in 4 to 27 {
            for x in 1 to COLUMNS - 1 {
                uword at = rowAt[y] + (x << 1)
                if peekw(screen + at) == BLANK {
                    put(x, y, emptyWord(x, y), 0)
                }
            }
        }
        sendRows()
        mega65.screen_on()
        dark = false
        lastFrame = mega65.FRAMECOUNT
    }

    ; What changed of the rows, to the picture chip: of each row the cells
    ; from the first that changed to the last, its screen RAM and its colours.
    sub sendRows() {
        ubyte y, first
        for y in 0 to PICTURE_ROWS - 1 {
            first = rowFirst[y]
            if first != NONE {
                uword at = rowAt[y] + (first << 1)
                uword count = ((rowLast[y] - first + 1) as uword) << 1
                mega65_dma.copy(screen + at, mega65_tiles.SCREEN_ADDRESS + at, count)
                mega65_dma.copy(colours + at, mega65_tiles.COLOR_ADDRESS + at, count)
                rowFirst[y] = NONE
                rowLast[y] = 0
            }
        }
    }

    sub flushCells() {
    }

    ; After vsync(): what changed is sent, and a page that was drawn is seen.
    sub present() {
        sendRows()
        if dark {
            mega65.screen_on()
            dark = false
        }
    }

    ; Wait for the next frame: the one after the last that was waited for.
    sub vsync() {
        while mega65.FRAMECOUNT == lastFrame {
        }
        lastFrame = mega65.FRAMECOUNT
    }

    sub enemyTile(ubyte role) -> ubyte {
        if role == 3 {
            return SHARD
        }
        return TRAIN + role
    }

    ; The drones, from the game's variables.  The game erases everything
    ; else that moves in every tick and draws it again; a drone mostly
    ; stays where it is for some ticks, so a drone's cell is written only
    ; when what should be there is not: it moved, it changed, or something
    ; that was drawn over it was erased.
    ;
    ; First the cells that drones left (they moved, or are gone) are erased
    ; as the game's eraser would, unless something else is there by now;
    ; then every drone is drawn where its cell does not show it.  In that
    ; order a drone is seen whatever left its cell: one like it that shared
    ; the cell and moved on, or a train's segment whose cell the next one
    ; moves into.
    sub drawDrones() {
        ubyte i, x, y, shade, tile
        uword value, at
        for i in 0 to 35 {
            value = droneWord[i]
            if value != 0 {
                if i >= game.droneLimit or game.hp[i] == 0 or game.ex[i] != droneX[i] or game.ey[i] != droneY[i] {
                    droneWord[i] = 0
                    at = droneAt[i]
                    if peekw(screen + at) == value and @(colours + at + 1) == droneShade[i] {
                        hot.restoreCell(droneX[i], droneY[i])
                    }
                }
            }
        }
        i = 0
        while i < game.droneLimit {
            y = game.ey[i]
            if game.hp[i] != 0 and y >= TOP and y < TOP + ROWS {
                ubyte kind = game.kind[i]
                if kind == game.TRAIN {
                    tile = TRAIN
                    shade = 3
                    if game.hasLeader[i] {
                        shade = 4
                    }
                    if game.volatileDrone[i] {
                        shade = 8
                    }
                    if game.mode == 0 and ((game.phase + i) & 8) != 0 {
                        tile = TRAIN_FLAP
                    }
                } else {
                    tile = kindTile[kind]
                    shade = kindShade[kind]
                    if game.volatileDrone[i] {
                        shade = 8
                    }
                }
                x = game.ex[i]
                if droneWord[i] == 0 {
                    droneX[i] = x
                    droneY[i] = y
                    droneAt[i] = rowAt[y] + (x << 1)
                }
                value = tileWord(x, y, tile)
                droneWord[i] = value
                droneShade[i] = shade
                at = droneAt[i]
                if peekw(screen + at) != value or @(colours + at + 1) != shade {
                    put(x, y, value, shade)
                }
            }
            i++
        }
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
            put(x, y, emptyWord(x, y), 0)
        } else {
            put(x, y, tileWord(x, y, tile), shade & 15)
        }
    }

    ; Erase a cell: for the 6502's routines, which keep X and Y.
    asmsub background(ubyte x @A, ubyte y @Y) clobbers(A) {
        %asm {{
            sta  p8v_eraseX
            sty  p8v_eraseY
            txa
            pha
            tya
            pha
            jsr  p8s_erase
            pla
            tay
            pla
            tax
            rts
        }}
    }

    ubyte eraseX, eraseY

    sub erase() {
        if eraseY >= TOP and eraseY < TOP + ROWS {
            put(eraseX, eraseY, emptyWord(eraseX, eraseY), 0)
        }
    }

    ; ---------------------------------------------------------------- text
    ; Text is drawn into the same cells, at a column and a row of the
    ; picture's 40 by 30, in a shade, and is seen at the next present().

    ; A tile or a character in a shade: for a page, where cell() is for the
    ; arena.
    sub glyph(ubyte x, ubyte y, ubyte tile, ubyte shade) {
        if tile >= 128 and tile <= LAST_TILE {
            put(x, y, mega65_tiles.FIRST_CHARACTER + tile - 128, shade)
        } else {
            put(x, y, mega65_tiles.screencode(tile), shade)
        }
    }

    sub caption(ubyte x, ubyte y, ubyte shade, str message) {
        ubyte i = 0
        while message[i] != 0 {
            put(x + i, y, mega65_tiles.screencode(message[i]), shade)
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
        ubyte x, y
        for y in row to row + height - 1 {
            for x in column to column + width - 1 {
                put(x, y, BLANK, 0)
            }
        }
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
    sub blastCells(ubyte blast, uword table) {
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
                ubyte code = @(table + (y + 1 - middleY) * 3 + (x + 1 - middleX))
                if code == EMPTY {
                    continue
                }
                if code == 0 {
                    put(x, y, emptyWord(x, y), 0)
                } else {
                    put(x, y, tileWord(x, y, code), 8)
                }
            }
        }
    }
}
