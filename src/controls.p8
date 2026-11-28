; Actions returned by each target's input.poll(). Multiple bits may be set together.
controls {
    const ubyte UP = 1
    const ubyte DOWN = 2
    const ubyte LEFT = 4
    const ubyte RIGHT = 8
    const ubyte HORIZONTAL = LEFT | RIGHT
    const ubyte VERTICAL = UP | DOWN
    const ubyte DIRECTIONS = HORIZONTAL | VERTICAL
    const ubyte FIRE = 16
    const ubyte START = 32
    const ubyte QUIT = 64
    const ubyte SELECT = 128
}
