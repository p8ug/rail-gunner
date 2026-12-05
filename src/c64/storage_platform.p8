; Where the high scores are kept on the Commodore 64: two files on the disk
; in drive 8, through the KERNAL.
;
; diskio.save() writes a file with a load address in front, which read()
; passes over.  After every use of the drive its status is read (its
; command channel): a drive with an error, such as the file that is not
; there yet, blinks its light until then.  On a C128 the processor is held
; at 1 MHz meanwhile (video.slow()): the KERNAL's routines for the serial
; bus count cycles.
%import diskio

storage {
    str[] names = ["railgunner.sco", "railgunner.bak"]
    ubyte[2] loadAddress

    ; Read what is in a slot (0 or 1), at most size bytes.
    ; Returns how many bytes that was: 0 when there is nothing.
    sub read(ubyte slot, uword buffer, uword size) -> uword {
        uword count = 0
        video.slow()
        if diskio.f_open(names[slot]) {
            if diskio.f_read(&loadAddress, 2) == 2 {
                count = diskio.f_read(buffer, size)
            }
            diskio.f_close()
        }
        void diskio.status_code()
        video.fast()
        return count
    }

    ; Put size bytes in a slot, in place of what is there.
    ; (The page says SAVING, and the sound stops: no button is read and no
    ; note is played until the drive is done.)
    sub write(ubyte slot, uword buffer, uword size) -> bool {
        screens.saving()
        audio.hush()
        video.slow()
        diskio.delete(names[slot])
        void diskio.status_code()
        bool done = diskio.save(names[slot], buffer, size)
        void diskio.status_code()
        video.fast()
        return done
    }
}
