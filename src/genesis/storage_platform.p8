; Where the high scores are kept on the Genesis: the cartridge's RAM, which a
; battery keeps (the genesissave module: the import is what makes the
; cartridge one with RAM).
;
; A slot is 64 bytes of it: how many bytes are there, then the bytes.
; Nothing ever clears that RAM, so a slot may hold anything at all when the
; cartridge is new: the scores block trusts a table only by its marker and
; its checksum.
%import genesissave

storage {
    const ubyte SLOT_SIZE = 64

    ; Read what is in a slot (0 or 1), at most size bytes.
    ; Returns how many bytes that was: 0 when there is nothing.
    sub read(ubyte slot, long buffer, uword size) -> uword {
        ubyte base = slot * SLOT_SIZE
        ubyte count = genesissave.read(base)
        if count == 0 or count >= SLOT_SIZE or count > size {
            return 0
        }
        ubyte i
        for i in 0 to count - 1 {
            @(buffer + i) = genesissave.read(base + 1 + i)
        }
        return count
    }

    ; Put size bytes in a slot, in place of what is there.  The count is
    ; written last: a save that is cut short leaves a slot that is not read.
    sub write(ubyte slot, long buffer, uword size) -> bool {
        if size == 0 or size >= SLOT_SIZE {
            return false
        }
        ubyte base = slot * SLOT_SIZE
        ubyte count = lsb(size)
        genesissave.write(base, 0)
        ubyte i
        for i in 0 to count - 1 {
            genesissave.write(base + 1 + i, @(buffer + i))
        }
        genesissave.write(base, count)
        return true
    }
}
