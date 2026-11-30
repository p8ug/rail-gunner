; Rail Gunner video for the Genesis: the arena, and how text gets to the
; screen (the pages and the HUD themselves are src/genesis/screens_platform.p8).
;
; The picture is 40 by 28 tiles: the game's grid is the X16's 40 columns
; here, and its rows 1 to 28 are the picture's 28 (the layers are moved up
; by a row).
;
; - Layer A is everything that is drawn.  The arena's cells are kept in RAM
;   (`map`, a word for a cell, rows of 64): cell() and background() write
;   there and note what of the row changed, and present(), after the wait
;   for the vertical blank, sends of each row the cells from the first that
;   changed to the last.  So a tick that erases what moves and draws it
;   again is not seen half done.  The drones are not erased and drawn in
;   every tick: drawDrones() writes only those that changed.
;   Text goes to the chip at once.
; - Layer B is the X16 version's grid of lines under the arena, drawn by
;   showGrid() and emptied by blackout().
; - blackout() switches the picture off, and present() or showGrid() on
;   again: a page is not seen while it is drawn.
;
; A cell's word is the chip's own: a tile and a palette.  A tile is there
; four times, with its dots as colour 1, 2, 4 or 8 of a palette, and a
; palette's colours 1, 2, 4 and 8 are four of the X16's sixteen: shade s is
; tile + 256 * (s & 3) in palette s / 4 (shadeWord[]).  The grid's lines
; and a blast's middle are tiles of their own from 1024, with colours 6 and
; 7 of palette 0.
;
; All of this is Prog8: the Genesis version is also there to see what the
; compiler's 68000 code costs.

%import syslib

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
    const ubyte BORDER_COLOR = 2
    const ubyte COLUMNS = 40            ; the grid's width, which is the arena's
    const bool DRAWS_DRONES = true      ; drawDrones() draws the drones, and only those that changed
    const bool SHOTS_ARE_SPRITES = false    ; the pulses and the bolts are cells of the grid

    const ubyte TOP = 3                 ; the rows of the grid that are cells: 3 to 27
    const ubyte ROWS = 25
    const ubyte BLASTS = 36             ; one for every drone
    const uword MIDDLE_TILE = 1024      ; a blast's middle: white, and orange where the tile says so
    const uword GRID_TILES = 1025       ; the grid's four: cell, right edge, bottom edge, corner
    const ubyte EMPTY = $ff             ; in a blast's table: a cell that is left as it is

    bool buffering                      ; set by the game for a tick; not needed here
    bool signed                         ; a sign took lines out of the grid
    bool dark                           ; the picture is off: blackout() to present() or showGrid()
    bool pending                        ; rows of the map changed and are not sent yet
    ubyte lastFrame
    long map                            ; the arena's cells: 32 rows of 64 words
    ; what of a row changed and is not sent yet: its first and its last
    ; column.  A row without changes has NONE as its first and 0 as its last.
    ubyte[32] rowFirst
    ubyte[32] rowLast
    const ubyte NONE = 255
    ; the drones as drawDrones() drew them last: a slot's cell and its
    ; word there, 0 for a slot that is not drawn
    ubyte[36] droneX
    ubyte[36] droneY
    uword[36] droneWord
    uword[36] droneAt                   ; where its cell is in the map
    ubyte[36] movedSlot                 ; the slots that drawDrones() found in a new cell
    ; a drone that is not a train: its tile and shade by its kind
    uword[4] kindWord = [$0200 + TRAIN, $4000 + PATROL, $0200 + ARMORED, $6300 + SHARD]
    ubyte[BLASTS] blastX
    ubyte[BLASTS] blastY
    ubyte[BLASTS] blastLife             ; ticks left of its flash; 0 is a free place
    ubyte blastsLive                    ; how many of them flash: mostly none
    ubyte[32] tileRows                  ; a tile as the chip wants it: four bits a dot
    uword[16] halves                    ; a tile's rows in colour 1: the left four dots, the right four
    uword[16] colours
    uword[40] gridRow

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
    ; The X16's sixteen colours (its colour 5 as the X16 version sets it), as
    ; the Genesis has them: three bits each of blue, green and red.
    uword[16] shades = [$0000, $0eee, $0008, $0eea, $0c4c, $06cc, $0a00, $06ee, $048c, $0046, $066e, $0222, $0666, $06ea, $0e80, $0aaa]
    const uword GRID_SHADE = $0466      ; the X16's grid colour at 60% of its brightness
    ; a shade as a cell's word without the tile: the tile's copy and the palette
    uword[16] shadeWord = [$0000, $0100, $0200, $0300, $2000, $2100, $2200, $2300,
                           $4000, $4100, $4200, $4300, $6000, $6100, $6200, $6300]
    ; four bits of a tile's row as four dots of colour 1
    uword[16] spread = [$0000, $0001, $0010, $0011, $0100, $0101, $0110, $0111,
                        $1000, $1001, $1010, $1011, $1100, $1101, $1110, $1111]
    ; What is in a blast's nine cells, row by row: a tile, 0 for an empty
    ; cell, or EMPTY.
    ubyte[9] ball = [162, 161, 163,  161, 160, 161,  164, 161, 165]
    ubyte[9] thins = [0, 152, 0,  152, 151, 152,  0, 152, 0]        ; the tick in which the corners go
    ubyte[9] sparks = [EMPTY, 152, EMPTY,  152, 151, 152,  EMPTY, 152, EMPTY]
    ubyte[9] gone = [0, 0, 0,  0, 0, 0,  0, 0, 0]

    sub init() {
        ubyte variant, r, n
        uword code
        genesis.screen_off()
        dark = true
        map = memory("arena", 4096, 2)
        ; every tile four times: its dots as colour 1, and that shifted to
        ; colour 2, 4 and 8
        for code in 0 to 165 {
            if code == 158 or code == 159 {
                continue
            }
            for r in 0 to 7 {
                ubyte bits = tileBits(lsb(code), r)
                halves[r * 2] = spread[bits >> 4]
                halves[r * 2 + 1] = spread[bits & 15]
            }
            for variant in 0 to 3 {
                for r in 0 to 15 {
                    uword half = halves[r] << variant
                    tileRows[r * 2] = msb(half)
                    tileRows[r * 2 + 1] = lsb(half)
                }
                genesis.tiles(code + variant * $0100, &tileRows, 1)
            }
        }
        ; a blast's middle: white (colour 2), orange (colour 6) where the second picture says
        for r in 0 to 7 {
            tileRow(r, blastArt[r], 2, blastArt[8 + r], 4)
        }
        genesis.tiles(MIDDLE_TILE, &tileRows, 1)
        ; the grid's tiles, in colour 7
        for n in 0 to 3 {
            ubyte picture = GRID_CELL + n
            if n == 3 {
                picture = GRID_CORNER
            }
            for r in 0 to 7 {
                tileRow(r, tileBits(picture, r), 7, 0, 0)
            }
            genesis.tiles(GRID_TILES + n, &tileRows, 1)
        }
        ; a palette's colours 1, 2, 4 and 8 are four shades
        for n in 0 to 3 {
            for r in 0 to 15 {
                colours[r] = 0
            }
            for r in 0 to 3 {
                colours[1 << r] = shades[n * 4 + r]
            }
            if n == 0 {
                colours[6] = shades[8]
                colours[7] = GRID_SHADE
            }
            genesis.palette(n * 16, &colours, 16)
        }
        genesis.scroll(genesis.LAYER_A, 0, 8)
        genesis.scroll(genesis.LAYER_B, 0, 8)
        genesis.hide_sprites()
        clearBlasts()
        lastFrame = lsb(genesis.frames)
        blackout()
    }

    ; A row of a tile's picture, a bit for a pixel.
    sub tileBits(ubyte code, ubyte r) -> ubyte {
        if code < 128 {
            return @(genesis.font() + (code as uword) * 8 + r)
        }
        if code < 158 {
            return art[((code - 128) as uword) * 8 + r]
        }
        if code == BLAST_MIDDLE {
            return blastArt[r]
        }
        return blastArt[(code - 159) * 8 + r]
    }

    ; Row r of tileRows from a row of bits: its dots are a colour, and that
    ; colour and more where the second row of bits has dots too.
    sub tileRow(ubyte r, ubyte bits, ubyte colour, ubyte more, ubyte moreColour) {
        uword left = spread[bits >> 4] * colour + spread[more >> 4] * moreColour
        uword right = spread[bits & 15] * colour + spread[more & 15] * moreColour
        ubyte at = r * 4
        tileRows[at] = msb(left)
        tileRows[at + 1] = lsb(left)
        tileRows[at + 2] = msb(right)
        tileRows[at + 3] = lsb(right)
    }

    sub close() {
    }

    sub setup() {
    }

    ; ---------------------------------------------------------------- pages

    ; A black page: the maps empty, the text white.  The picture is off
    ; until present() or showGrid().
    sub blackout() {
        ubyte i
        uword at
        if not dark {
            genesis.screen_off()
            dark = true
        }
        for at in 0 to 4094 step 2 {
            pokew(map + at, 0)
        }
        for i in 0 to 31 {
            rowFirst[i] = NONE
            rowLast[i] = 0
        }
        pending = false
        for i in 0 to 35 {
            droneWord[i] = 0
        }
        genesis.map_clear(genesis.LAYER_A, 0)
        genesis.map_clear(genesis.LAYER_B, 0)
        signed = false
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

    ; The arena that the game drew into the grid, in view, with its lines.
    sub showGrid() {
        ubyte x, y
        ; the grid, under the arena: lines above and to the left of each cell
        for x in 1 to COLUMNS - 1 {
            gridRow[x] = GRID_TILES
        }
        gridRow[COLUMNS - 1] = GRID_TILES + 1
        for y in 4 to 26 {
            genesis.cells(genesis.LAYER_B, 1, y, &gridRow + 2, COLUMNS - 1)
        }
        for x in 1 to COLUMNS - 1 {
            gridRow[x] = GRID_TILES + 2
        }
        gridRow[COLUMNS - 1] = GRID_TILES + 3
        genesis.cells(genesis.LAYER_B, 1, 27, &gridRow + 2, COLUMNS - 1)
        signed = false
        for y in TOP to TOP + ROWS - 1 {
            rowFirst[y] = 0
            rowLast[y] = COLUMNS - 1
        }
        sendRows()
        genesis.screen_on()
        dark = false
        lastFrame = lsb(genesis.frames)
    }

    ; What changed of the map's rows, to the picture chip: of each row
    ; the cells from the first that changed to the last.
    sub sendRows() {
        ubyte y, first
        for y in TOP to TOP + ROWS - 1 {
            first = rowFirst[y]
            if first != NONE {
                genesis.cells(genesis.LAYER_A, first, y, map + ((y as uword) << 7) + (first << 1), rowLast[y] - first + 1)
                rowFirst[y] = NONE
                rowLast[y] = 0
            }
        }
        pending = false
    }

    sub flushCells() {
        pending = true
    }

    ; After vsync(): what the tick drew is sent, and a page that was drawn
    ; is seen.
    sub present() {
        if pending {
            sendRows()
        }
        if dark {
            genesis.screen_on()
            dark = false
        }
    }

    ; Wait for the next frame: the vertical blank after the last one that
    ; was waited for.
    sub vsync() {
        while lsb(genesis.frames) == lastFrame {
        }
        lastFrame = lsb(genesis.frames)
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
    ; that was drawn over it was erased.  A drone that moved or is gone
    ; leaves its cell as the game's eraser would, unless something else
    ; is there by now.  Those that moved are drawn when all the old cells
    ; are erased: a train's segment moves into the cell of the one before it.
    sub drawDrones() {
        ubyte i, x, y
        ubyte moved = 0
        uword value, old
        for i in 0 to 35 {
            old = droneWord[i]
            if i >= game.droneLimit or game.hp[i] == 0 {
                if old != 0 {
                    droneWord[i] = 0
                    if peekw(map + droneAt[i]) == old {
                        hot.restoreCell(droneX[i], droneY[i])
                    }
                }
                continue
            }
            ubyte kind = game.kind[i]
            if kind == game.TRAIN {
                value = $0300 + TRAIN               ; shade 3
                if game.hasLeader[i] {
                    value = $2000 + TRAIN           ; shade 4
                }
                if game.volatileDrone[i] {
                    value = $4000 + TRAIN           ; shade 8
                }
                if game.mode == 0 and ((game.phase + i) & 8) != 0 {
                    value += TRAIN_FLAP - TRAIN
                }
            } else {
                value = kindWord[kind]
                if game.volatileDrone[i] {
                    value = (value & $00ff) + $4000
                }
            }
            x = game.ex[i]
            y = game.ey[i]
            if old != 0 and x == droneX[i] and y == droneY[i] {
                ; where it was: is it still what is seen there?
                if peekw(map + droneAt[i]) != value {
                    pokew(map + droneAt[i], value)
                                        if x < rowFirst[y] {
                        rowFirst[y] = x
                    }
                    if x > rowLast[y] {
                        rowLast[y] = x
                    }
                    droneWord[i] = value
                }
                continue
            }
            if old != 0 and peekw(map + droneAt[i]) == old {
                hot.restoreCell(droneX[i], droneY[i])
            }
            droneWord[i] = 0
            if y >= TOP and y < TOP + ROWS {
                droneX[i] = x
                droneY[i] = y
                droneAt[i] = ((y as uword) << 7) + (x << 1)
                droneWord[i] = value
                movedSlot[moved] = i
                moved++
            }
        }
        x = 0
        while x < moved {
            i = movedSlot[x]
            pokew(map + droneAt[i], droneWord[i])
            y = droneY[i]
            if droneX[i] < rowFirst[y] {
                rowFirst[y] = droneX[i]
            }
            if droneX[i] > rowLast[y] {
                rowLast[y] = droneX[i]
            }
            x++
        }
    }

    sub drawShots() {
    }

    ; ---------------------------------------------------------------- the grid

    ; Put a tile in a shade (a colour of the X16 version) in a cell.  A tile
    ; below 128 is a character of the X16's text: the empty cell here.
    sub cell(ubyte x, ubyte y, ubyte tile, ubyte shade) {
        if y < TOP or y >= TOP + ROWS {
            return
        }
        uword value = 0
        if tile >= 128 {
            value = shadeWord[shade & 15] + tile
        }
        pokew(map + ((y as uword) << 7) + (x << 1), value)
        if x < rowFirst[y] {
            rowFirst[y] = x
        }
        if x > rowLast[y] {
            rowLast[y] = x
        }
    }

    ; Erase a cell.
    sub background(ubyte x, ubyte y) {
        if y < TOP or y >= TOP + ROWS {
            return
        }
        pokew(map + ((y as uword) << 7) + (x << 1), 0)
        if x < rowFirst[y] {
            rowFirst[y] = x
        }
        if x > rowLast[y] {
            rowLast[y] = x
        }
    }

    ; ---------------------------------------------------------------- text
    ; Text goes to the picture chip at once, at a column and a row of the
    ; picture's 40 by 30 (rows 1 to 28 are seen), in a shade.

    ; A tile or a character in a shade: for a page, where cell() is for the
    ; arena.
    sub glyph(ubyte x, ubyte y, ubyte tile, ubyte shade) {
        genesis.cell(genesis.LAYER_A, x, y, shadeWord[shade] + tile)
    }

    sub caption(ubyte x, ubyte y, ubyte shade, str message) {
        ubyte i = 0
        uword colour = shadeWord[shade]
        while message[i] != 0 {
            genesis.cell(genesis.LAYER_A, x + i, y, colour + message[i])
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
    ; and rows: what is there goes, and the grid's lines from under it,
    ; until showGrid() shows the arena anew.
    sub sign(ubyte column, ubyte row, ubyte width, ubyte height) {
        ubyte x, y
        for y in row to row + height - 1 {
            for x in column to column + width - 1 {
                genesis.cell(genesis.LAYER_B, x, y, 0)
                genesis.cell(genesis.LAYER_A, x, y, 0)
            }
        }
        signed = true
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
    sub blastCells(ubyte blast, long table) {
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
                uword value = 0
                if code == BLAST_MIDDLE {
                    value = MIDDLE_TILE
                } else if code != 0 {
                    value = shadeWord[8] + code
                }
                pokew(map + ((y as uword) << 7) + (x << 1), value)
                if x < rowFirst[y] {
                    rowFirst[y] = x
                }
                if x > rowLast[y] {
                    rowLast[y] = x
                }
            }
        }
    }
}
