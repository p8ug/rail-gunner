; Where the high scores are kept on the host: host_save's slots 0 and 1, files
; in the folder that the system has for a program's data (host_save.where()).
; A slot is written whole to another file and then put in the old one's
; place, so a game that is stopped while it saves leaves the old scores.
%import host_save

storage {
    ; Read what is in a slot (0 or 1), at most size bytes.
    ; Returns how many bytes that was: 0 when there is nothing.
    sub read(ubyte slot, ^^ubyte buffer, uword size) -> uword {
        return host_save.read(slot, buffer, size)
    }

    ; Put size bytes in a slot, in place of what is there.
    sub write(ubyte slot, ^^ubyte buffer, uword size) -> bool {
        return host_save.write(slot, buffer, size)
    }
}
