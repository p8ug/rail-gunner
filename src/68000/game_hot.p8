; The routines of the game that are assembly on a 6502: what is done for
; every object in every tick, and so is most of a busy tick's time.
;
; This is their version in Prog8, for a machine with another processor (the
; Genesis's 68000: -srcdirs has src/68000 after the machine's directory).
; src/6502/game_hot.p8 has the assembly, which says what each has to do: a
; change there needs its counterpart here.  The loops over the drones look
; at slot 0 whatever the limit is, as the assembly's do.
;
; The game's variables are the game block's: these routines belong to
; src/game.p8 and are only here because of their language.

hot {
    ; Erase everything that moves: the game draws it again afterwards.
    sub eraseObjects() {
        ubyte i
        restoreCell(game.px, game.py)
        ; (a machine whose video block draws the drones erases those that
        ; moved itself, with restoreCell(): in the Life modes too)
        if not video.DRAWS_DRONES {
            i = 0
            repeat {
                if game.hp[i] != 0 {
                    restoreCell(game.ex[i], game.ey[i])
                }
                i++
                if i >= game.droneLimit {
                    break
                }
            }
        }
        if not video.SHOTS_ARE_SPRITES {
            for i in 0 to game.PULSES - 1 {
                if game.sx[i] != 0 {
                    restoreCell(game.sx[i], game.sy[i])
                }
            }
            for i in 0 to game.BOLTS - 1 {
                if game.bx[i] != 0 {
                    restoreCell(game.bx[i], game.by[i])
                }
            }
        }
        for i in 0 to game.DROPS - 1 {
            if game.life[i] != 0 {
                restoreCell(game.dx[i], game.dy[i])
            }
        }
    }

    ; What is in a cell when nothing that moves is: a cell of the Life
    ; field, or nothing.
    sub restoreCell(ubyte x, ubyte y) {
        if game.fieldMode {
            game.restoreX = x
            game.restoreY = y
            game.restoreLifeCell()
        } else {
            video.background(x, y)
        }
    }

    ; Note which rows have anything that a shot could hit, and which columns.
    sub markRows() {
        ubyte i
        for i in 0 to 29 {
            game.rowTargets[i] = 0
        }
        for i in 0 to 39 {
            game.colTargets[i] = 0
        }
        i = 0
        repeat {
            if game.hp[i] != 0 {
                game.rowTargets[game.ey[i]] = 1
                game.colTargets[game.ex[i]] = 1
            }
            i++
            if i >= game.droneLimit {
                break
            }
        }
        for i in 0 to game.RAIL_PODS - 1 {
            if game.railPodAge[i] != 0 {
                game.rowTargets[game.railPodY[i]] = 1
                game.colTargets[game.railPodX[i]] = 1
            }
        }
        for i in 0 to game.DROPS - 1 {
            if game.life[i] != 0 {
                game.rowTargets[game.dy[i]] = 1
                game.colTargets[game.dx[i]] = 1
            }
        }
        for i in 0 to game.BOLTS - 1 {
            if game.bx[i] != 0 {
                game.rowTargets[game.by[i]] = 1
                game.colTargets[game.bx[i]] = 1
            }
        }
    }

    ; The slot of what is in a cell, or $ff: the first in slot order.  Only
    ; the player can target a rail pod's falling charge.
    sub railPodAt(ubyte x, ubyte y, bool includeCharge) -> ubyte {
        ubyte i
        for i in 0 to game.RAIL_PODS - 1 {
            if game.railPodY[i] == y and game.railPodX[i] == x {
                ubyte age = game.railPodAge[i]
                if age != 0 and (age < game.RAIL_POD_CHARGE or includeCharge) {
                    return i
                }
            }
        }
        return $ff
    }

    sub boltAt(ubyte x, ubyte y) -> ubyte {
        ubyte i
        for i in 0 to game.BOLTS - 1 {
            if game.by[i] == y and game.bx[i] == x {
                return i
            }
        }
        return $ff
    }

    sub droneAt(ubyte x, ubyte y) -> ubyte {
        ubyte i = 0
        repeat {
            if game.ey[i] == y and game.ex[i] == x and game.hp[i] != 0 {
                return i
            }
            i++
            if i >= game.droneLimit {
                break
            }
        }
        return $ff
    }

    sub podAt(ubyte x, ubyte y) -> ubyte {
        ubyte i
        for i in 0 to game.DROPS - 1 {
            if game.dy[i] == y and game.dx[i] == x and game.life[i] != 0 {
                return i
            }
        }
        return $ff
    }

    ; Clear what is inside the blast; a drone is wrecked.
    sub blastTargets() {
        ubyte i = 0
        repeat {
            if game.hp[i] != 0 and inBlast(game.ex[i], game.ey[i]) {
                game.hp[i] = 0
                game.wreck(i)
            }
            i++
            if i >= game.droneLimit {
                break
            }
        }
        for i in 0 to game.DROPS - 1 {
            if game.life[i] != 0 and inBlast(game.dx[i], game.dy[i]) {
                game.life[i] = 0
            }
        }
        for i in 0 to game.BOLTS - 1 {
            if game.bx[i] != 0 and inBlast(game.bx[i], game.by[i]) {
                game.bx[i] = 0
            }
        }
        for i in 0 to game.RAIL_PODS - 1 {
            if game.railPodAge[i] != 0 and inBlast(game.railPodX[i], game.railPodY[i]) {
                game.railPodAge[i] = 0
            }
        }
    }

    sub inBlast(ubyte x, ubyte y) -> bool {
        return y >= game.blastTop and y < game.blastBottom and x >= game.blastLeft and x < game.blastRight
    }
}
