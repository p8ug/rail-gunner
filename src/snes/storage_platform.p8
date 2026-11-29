; Where the high scores are kept on the SNES: the page of the cartridge's RAM
; that keeps what is written to it when the machine is off (snessave.ram, 256
; bytes, with a battery in the cartridge).
;
; A slot is 64 bytes of it: how many bytes are there, then the bytes.
; Nothing ever clears that page, so a slot may hold anything at all when the
; cartridge is new: the scores block trusts a table only by its marker and
; its checksum.
; The import is what gives the cartridge its RAM and its battery: without it
; an emulator writes no save file.
%import snessave

storage {
    const ubyte SLOT_SIZE = 64

    ; Read what is in a slot (0 or 1), at most size bytes.
    ; Returns how many bytes that was: 0 when there is nothing.
    sub read(ubyte slot, uword buffer, uword size) -> uword {
        ubyte base = slot * SLOT_SIZE
        ubyte count = snessave.ram[base]
        if count == 0 or count >= SLOT_SIZE or count > size {
            return 0
        }
        ubyte i
        for i in 0 to count - 1 {
            @(buffer + i) = snessave.ram[base + 1 + i]
        }
        return count
    }

    ; Put size bytes in a slot, in place of what is there.  The count is
    ; written last: a save that is cut short leaves a slot that is not read.
    sub write(ubyte slot, uword buffer, uword size) -> bool {
        if size == 0 or size >= SLOT_SIZE {
            return false
        }
        ubyte base = slot * SLOT_SIZE
        ubyte count = lsb(size)
        snessave.ram[base] = 0
        ubyte i
        for i in 0 to count - 1 {
            snessave.ram[base + 1 + i] = @(buffer + i)
        }
        snessave.ram[base] = count
        return true
    }
}
