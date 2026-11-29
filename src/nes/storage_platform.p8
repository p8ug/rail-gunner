; Where the high scores are kept on the NES: nowhere yet.  The table is empty
; when the program starts, and a save says that it failed.
storage {
    sub read(ubyte slot, uword buffer, uword size) -> uword {
        return 0
    }

    sub write(ubyte slot, uword buffer, uword size) -> bool {
        return false
    }
}
