; The prototype's scene: what a busy tick of Rail Gunner asks of the video
; block, without the game.  Every tick it erases all its objects and draws
; them again, as the game does.  proto/nes/README.md has the rest.
;
; The buttons that are held when it starts choose the scene (nth --pad):
;   A ($80)      the ship, the pulses and the bolts are sprites, not cells
;   B ($40)      a cellular mode: 36 cells that stay, a generation every 16 ticks
;   Select ($20) a vertical blank's budget of 60 units, not 100
;   Start ($10)  no trains: half the load
;   Up ($08)     the vertical blank calls video.write(): for the library with the hook
%import video
%zeropage basicsafe

main {
    const ubyte XMIN = 1
    const ubyte XMAX = 28
    const ubyte YMIN = 4
    const ubyte YMAX = 26
    const ubyte SEGMENTS = 30       ; three trains of ten
    const ubyte LOOSE = 6
    const ubyte PULSES = 12
    const ubyte BOLTS = 5
    const ubyte PODS = 12
    const ubyte CELLS = 36

    ubyte[SEGMENTS] tx
    ubyte[SEGMENTS] ty
    bool[3] leftward
    ubyte[LOOSE] lx
    ubyte[LOOSE] ly
    bool[LOOSE] lLeft
    bool[LOOSE] lUp
    ubyte[PULSES] sx
    ubyte[PULSES] sy                ; 0: not there
    ubyte[BOLTS] bx
    ubyte[BOLTS] by
    ubyte[PODS] podX
    ubyte[PODS] podY
    ubyte[CELLS] cx
    ubyte[CELLS] cy
    ubyte px = 14
    ubyte py = YMAX
    bool shipLeft
    ubyte gunRow = YMIN
    ubyte gunColumn = XMIN
    ubyte beam, beamRow             ; ticks left of the rail shot, and its row
    ubyte blast, blastX, blastY
    ubyte phase
    ubyte @shared ticks
    ubyte seed = 77
    bool sprites, cellular, trains

    sub rnd() -> ubyte {
        seed = seed * 5 + 113
        return (seed >> 2) ^ seed
    }

    sub start() {
        ubyte pad = nes.pad(0)
        sprites = pad & nes.PAD_A != 0
        cellular = pad & nes.PAD_B != 0
        trains = not cellular and pad & nes.PAD_START == 0
        video.init()
        if pad & nes.PAD_SELECT != 0 {
            video.budgetMax = 60
        }
        setup()
        if pad & nes.PAD_UP != 0 {
            video.hook()
            repeat {
                tick()
                video.flush()
                video.vsync()
                ticks++
            }
        }
        repeat {
            tick()
            video.flush()
            video.waitBlank()
            video.write()
            ticks++
        }
    }

    sub setup() {
        ubyte i
        ; the frame
        for i in 0 to 29 {
            video.cell(i, video.TOP, video.BAR, 2)
            video.cell(i, video.TOP + video.ROWS - 1, video.BAR, 2)
        }
        for i in video.TOP + 1 to video.TOP + video.ROWS - 2 {
            video.cell(0, i, video.RAIL, 2)
            video.cell(29, i, video.RAIL, 2)
        }
        for i in 0 to SEGMENTS - 1 {
            tx[i] = 12 - i % 10
            ty[i] = YMIN + 2 * (i / 10)
        }
        for i in 0 to LOOSE - 1 {
            lx[i] = 3 + i * 4
            ly[i] = 12 + i
        }
        for i in 0 to BOLTS - 1 {
            bx[i] = 2 + i * 5
            by[i] = YMIN + i * 4
        }
        for i in 0 to PODS - 1 {
            podX[i] = 2 + i * 2
            podY[i] = 21 + (i & 3)
        }
        for i in 0 to CELLS - 1 {
            cx[i] = XMIN + rnd() % 28
            cy[i] = YMIN + rnd() % 21
        }
        if sprites {
            nes.sprite_tile(0, 1, 0)
            for i in 1 to PULSES {
                nes.sprite_tile(i, 5, 0)
            }
            for i in PULSES + 1 to PULSES + BOLTS {
                nes.sprite_tile(i, 10, 0)
            }
        }
    }

    sub tick() {
        ubyte i
        phase++

        ; ---- erase everything that can move
        if not sprites {
            video.background(px, py)
            for i in 0 to PULSES - 1 {
                if sy[i] != 0 {
                    video.background(sx[i], sy[i])
                }
            }
            for i in 0 to BOLTS - 1 {
                video.background(bx[i], by[i])
            }
        }
        if trains {
            for i in 0 to SEGMENTS - 1 {
                video.background(tx[i], ty[i])
            }
        }
        if cellular {
            for i in 0 to CELLS - 1 {
                video.background(cx[i], cy[i])
            }
        } else {
            for i in 0 to LOOSE - 1 {
                video.background(lx[i], ly[i])
            }
        }
        for i in 0 to PODS - 1 {
            video.background(podX[i], podY[i])
        }
        video.cell(0, gunRow, video.RAIL, 2)
        video.cell(gunColumn, video.TOP + video.ROWS - 1, video.BAR, 2)
        if beam != 0 {
            for i in XMIN to XMAX {
                video.background(i, beamRow)
            }
        }
        if blast != 0 {
            square(true)
        }

        ; ---- move
        if phase % 3 == 0 {
            if shipLeft {
                px--
                if px == 3  shipLeft = false
            } else {
                px++
                if px == 26  shipLeft = true
            }
        }
        for i in 0 to PULSES - 1 {
            if sy[i] != 0 {
                sy[i]--
                if sy[i] < YMIN  sy[i] = 0
            }
        }
        if phase % 6 == 0 {
            ubyte lane = px - 1
            for i in 0 to PULSES - 1 {
                if sy[i] == 0 and lane <= px + 1 {
                    sx[i] = lane
                    sy[i] = py - 1
                    lane++
                }
            }
        }
        if phase & 1 == 0 {
            for i in 0 to BOLTS - 1 {
                by[i]++
                if by[i] > YMAX {
                    by[i] = YMIN
                    bx[i] = XMIN + rnd() % 28
                }
            }
        }
        if trains {
            ubyte train
            for train in 0 to 2 {
                ubyte head = train * 10
                for i in head + 9 downto head + 1 {
                    tx[i] = tx[i - 1]
                    ty[i] = ty[i - 1]
                }
                if leftward[train] {
                    if tx[head] > XMIN {
                        tx[head]--
                    } else {
                        leftward[train] = false
                        ty[head]++
                    }
                } else {
                    if tx[head] < XMAX {
                        tx[head]++
                    } else {
                        leftward[train] = true
                        ty[head]++
                    }
                }
                if ty[head] > 19  ty[head] = YMIN
            }
        }
        if cellular {
            if phase & 15 == 0 {
                ; a generation: half of the cells are born somewhere else
                for i in 0 to CELLS - 1 step 2 {
                    cx[i] = XMIN + rnd() % 28
                    cy[i] = YMIN + rnd() % 21
                }
            }
        } else if phase & 1 == 0 {
            for i in 0 to LOOSE - 1 {
                if lLeft[i] {
                    lx[i]--
                    if lx[i] == XMIN  lLeft[i] = false
                } else {
                    lx[i]++
                    if lx[i] == XMAX  lLeft[i] = true
                }
                if lUp[i] {
                    ly[i]--
                    if ly[i] == 8  lUp[i] = false
                } else {
                    ly[i]++
                    if ly[i] == 20  lUp[i] = true
                }
            }
        }
        if phase & 3 == 0 {
            gunRow++
            if gunRow > YMAX  gunRow = YMIN
            gunColumn++
            if gunColumn > XMAX  gunColumn = XMIN
        }
        if beam != 0 {
            beam--
        } else if phase & 127 == 64 {
            beam = 8
            beamRow = gunRow
        }
        if blast != 0 {
            blast--
        } else if phase & 31 == 16 {
            blast = 10
            blastX = 4 + rnd() % 22
            blastY = 8 + rnd() % 12
        }
        if phase & 7 == 0 {
            video.hudDirty = 1
        }

        ; ---- draw everything again
        if blast != 0 {
            square(false)
        }
        if beam != 0 {
            for i in XMIN to XMAX {
                video.cell(i, beamRow, video.RAIL, 7)
            }
        }
        for i in 0 to PODS - 1 {
            ubyte podShade = 13
            if i < 4 and phase & 2 != 0 {
                podShade = 7
            }
            video.cell(podX[i], podY[i], video.POD_WAKING, podShade)
        }
        if trains {
            for i in 0 to SEGMENTS - 1 {
                ubyte wing = video.TRAIN
                ubyte wingColor = 3
                if (phase + i) & 8 != 0 {
                    wing = video.TRAIN_FLAP
                }
                if i % 10 == 0 {
                    wingColor = 8
                }
                video.cell(tx[i], ty[i], wing, wingColor)
            }
        }
        if cellular {
            for i in 0 to CELLS - 1 {
                video.cell(cx[i], cy[i], video.CELL, 5)
            }
        } else {
            for i in 0 to LOOSE - 1 {
                video.cell(lx[i], ly[i], video.PATROL + (i & 1), 2)
            }
        }
        video.cell(0, gunRow, video.GUN_RIGHT, 1)
        video.cell(gunColumn, video.TOP + video.ROWS - 1, video.GUN_UP, 1)
        if sprites {
            video.spriteAt(0, px, py)
            for i in 0 to PULSES - 1 {
                if sy[i] != 0 {
                    video.spriteAt(i + 1, sx[i], sy[i])
                } else {
                    nes.sprite_hide(i + 1)
                }
            }
            for i in 0 to BOLTS - 1 {
                video.spriteAt(PULSES + 1 + i, bx[i], by[i])
            }
        } else {
            for i in 0 to BOLTS - 1 {
                video.cell(bx[i], by[i], video.BOLT, 2)
            }
            for i in 0 to PULSES - 1 {
                if sy[i] != 0 {
                    video.cell(sx[i], sy[i], video.PULSE, 7)
                }
            }
            video.cell(px, py, video.SHIP, 1)
        }
    }

    ; a blast's three by three cells
    sub square(bool erase) {
        ubyte x, y
        for y in blastY - 1 to blastY + 1 {
            for x in blastX - 1 to blastX + 1 {
                if erase {
                    video.background(x, y)
                } else {
                    video.cell(x, y, video.BURST, 1)
                }
            }
        }
    }
}
