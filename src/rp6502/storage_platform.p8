; Where the high scores are kept on the Picocomputer: two files on SAVE:, the
; drive that every machine has for the saves of the program that runs (the
; machine keeps it in one file beside the ROM, rail_gunner.sav, or where an
; emulator keeps its saves), so they are found again wherever the game is run.
; The machine's files have no load address in front.
%import diskio

storage {
    str[] names = ["SAVE:railgunner.sco", "SAVE:railgunner.bak"]

    ; Read what is in a slot (0 or 1), at most size bytes.
    ; Returns how many bytes that was: 0 when there is nothing.
    sub read(ubyte slot, uword buffer, uword size) -> uword {
        uword count = 0
        if diskio.f_open(names[slot]) {
            count = diskio.f_read(buffer, size)
            diskio.f_close()
        }
        return count
    }

    ; Put size bytes in a slot, in place of what is there.
    sub write(ubyte slot, uword buffer, uword size) -> bool {
        diskio.delete(names[slot])
        return diskio.save_raw(names[slot], buffer, size)
    }
}
