; Where the high scores are kept on the MEGA65: two files on the disk in
; drive 8 (the disk image that is mounted), through the KERNAL.
;
; diskio.save() writes a file with a load address in front, which read()
; passes over.  After every use of the drive its status is read (its
; command channel): a drive with an error, such as the file that is not
; there yet, blinks its light until then.  The KERNAL's disk routines may
; switch the MEGA65's own registers of the picture chip off:
; mega65.unlock() after each.
%import diskio

storage {
    str[] names = ["railgunner.sco", "railgunner.bak"]
    ubyte[2] loadAddress

    ; Read what is in a slot (0 or 1), at most size bytes.
    ; Returns how many bytes that was: 0 when there is nothing.
    sub read(ubyte slot, uword buffer, uword size) -> uword {
        uword count = 0
        if diskio.f_open(names[slot]) {
            if diskio.f_read(&loadAddress, 2) == 2 {
                count = diskio.f_read(buffer, size)
            }
            diskio.f_close()
        }
        void diskio.status_code()
        mega65.unlock()
        return count
    }

    ; Put size bytes in a slot, in place of what is there.
    sub write(ubyte slot, uword buffer, uword size) -> bool {
        diskio.delete(names[slot])
        void diskio.status_code()
        bool done = diskio.save(names[slot], buffer, size)
        void diskio.status_code()
        mega65.unlock()
        return done
    }
}
