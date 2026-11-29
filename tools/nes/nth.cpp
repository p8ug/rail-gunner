// nth: a NES without a window, for measuring.
//
// It runs a cartridge image with the MMC1 (what p8c -target nesmmc1 writes)
// and counts, for every frame, what the program spends and when it writes to
// the PPU.  It is not an emulator of the picture: the PPU here is its
// registers and its memory, which nth.py turns into a picture afterwards.
//
//   nth IMAGE.nes [--frames N] [--pad BYTE] [--idle LO-HI] [--watch A,B,...]
//                 [--log FILE] [--profile FILE] [--dump FILE] [--script FILE]
//                 [--save FILE] [--apu FILE]
//
//   --pad BYTE     the buttons held on the first controller, as nes.pad()
//                  gives them (hex: 80 A, 40 B, 20 Select, 10 Start, 08 up,
//                  04 down, 02 left, 01 right)
//   --script FILE  what happens at the start of a frame, a line for each:
//                    FRAME pad BYTE          the buttons held from then on
//                    FRAME poke ADDRESS BYTE a byte of memory (hex)
//                  in the order of the frames
//   --save FILE    the cartridge's battery: the last page of its RAM
//                  ($7f00-$7fff) is read from the file at the start, when
//                  there is one, and written to it at the end.  Without a
//                  file the page is $ff, as nothing clears it
//   --apu FILE     "frame register value" (hex but for the frame) for every
//                  write to the sound registers $4000-$4013 and $4015
//   --idle LO-HI   addresses (hex) of the loop that waits for the vertical
//                  blank: time there is not counted as the program's
//   --watch ...    addresses (hex) of bytes that the log gets for every frame
//   --log FILE     a line for every frame:
//                    frame  busy  nmi  writes  last  late  watched bytes
//                  busy: cycles of the program outside the idle loop and the
//                  vertical blank's routine; nmi: cycles in that routine;
//                  writes: bytes written to $2007; last: the cycle after the
//                  start of the vertical blank of the frame's last write to
//                  $2000-$2007 made within the first 5000; late: writes to
//                  $2005-$2007 after the blank's end (cycle 2273) with the
//                  picture on
//   --profile FILE "address cycles times" for every instruction that ran
//   --from FRAME   the profile begins at that frame
//   --dump FILE    at the end: the PPU's 16 KB, its 32 colours, the 256 bytes
//                  of the sprites, and the control and mask registers
//
// A frame is 29780.5 cycles (NTSC), of which the vertical blank is the first
// 2273 here.  The CPU is the 65C02 core of the GameTank's harness: the NES
// has a 6502 without the 65C02's instructions, which p8c does not write for
// this target, and a few instructions differ by a cycle.
//
// Build:  c++ -O2 -std=c++17 -o nth nth.cpp ../gametank/mos6502/mos6502.cpp

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include "../gametank/mos6502/mos6502.h"

static const int VBLANK = 2273;

static mos6502 *cpu;
static std::vector<uint8_t> prg;
static uint8_t ram[0x800], cartram[0x2000], vram[0x4000], palette[32], oam[256];
static uint8_t ppuctrl, ppumask, ppustatus, oamaddr, latch_high, pad_state, pad_shift;
static bool ppu_toggle, pad_strobe;
static uint16_t ppuaddr;
static uint8_t mmc_shift = 0x10, mmc_bank;
static int banks;
static FILE *apu;
static long now;
static uint64_t total, frame_start, extra;
static uint64_t data_writes, late_writes, last_write;

static uint16_t mirror(uint16_t a) {
    a &= 0x3fff;
    if (a >= 0x3000 && a < 0x3f00) a -= 0x1000;
    if (a >= 0x2000 && a < 0x3000) a = 0x2000 | (a & 0x7ff);     // two tables side by side
    return a;
}

static void ppu_touch(bool data) {
    uint64_t at = total - frame_start;
    if (at < 5000 && at > last_write) last_write = at;
    if (data && at >= VBLANK && (ppumask & 0x18)) late_writes++;
}

static uint8_t mem_read(uint16_t a) {
    if (a < 0x2000) return ram[a & 0x7ff];
    if (a < 0x4000) {
        if ((a & 7) == 2) {
            uint8_t v = ppustatus;
            ppustatus &= 0x7f;
            ppu_toggle = false;
            return v;
        }
        return 0;
    }
    if (a == 0x4016) {
        uint8_t bit = (pad_shift & 0x80) ? 1 : 0;
        if (!pad_strobe) pad_shift = (pad_shift << 1) | 1;
        return 0x40 | bit;
    }
    if (a < 0x6000) return 0;
    if (a < 0x8000) return cartram[a - 0x6000];
    if (a < 0xc000) return prg[mmc_bank * 0x4000 + (a - 0x8000)];
    return prg[(banks - 1) * 0x4000 + (a - 0xc000)];
}

static void mem_write(uint16_t a, uint8_t v) {
    if (a < 0x2000) { ram[a & 0x7ff] = v; return; }
    if (a < 0x4000) {
        switch (a & 7) {
        case 0: ppuctrl = v; ppu_touch(false); break;
        case 1: ppumask = v; ppu_touch(false); break;
        case 3: oamaddr = v; break;
        case 4: oam[oamaddr++] = v; break;
        case 5: ppu_toggle = !ppu_toggle; ppu_touch(true); break;
        case 6:
            if (!ppu_toggle) latch_high = v & 0x3f;
            else ppuaddr = (latch_high << 8) | v;
            ppu_toggle = !ppu_toggle;
            ppu_touch(true);
            break;
        case 7:
            if ((ppuaddr & 0x3fff) >= 0x3f00) {
                uint8_t i = ppuaddr & 0x1f;
                if ((i & 0x13) == 0x10) i &= 0x0f;
                palette[i] = v & 0x3f;
            } else vram[mirror(ppuaddr)] = v;
            ppuaddr += (ppuctrl & 4) ? 32 : 1;
            data_writes++;
            ppu_touch(true);
            break;
        }
        return;
    }
    if (a == 0x4014) {
        for (int i = 0; i < 256; i++) oam[(oamaddr + i) & 255] = ram[((v << 8) | i) & 0x7ff];
        extra += 513;
        return;
    }
    if (a == 0x4016) {
        pad_strobe = v & 1;
        if (pad_strobe) pad_shift = pad_state;
        return;
    }
    if (a < 0x4016 && apu && (a <= 0x4013 || a == 0x4015)) fprintf(apu, "%ld %04x %02x\n", now, a, v);
    if (a < 0x6000) return;
    if (a < 0x8000) { cartram[a - 0x6000] = v; return; }
    if (v & 0x80) { mmc_shift = 0x10; return; }
    bool full = mmc_shift & 1;
    mmc_shift = (mmc_shift >> 1) | ((v & 1) << 4);
    if (full) {
        if ((a & 0x6000) == 0x6000) mmc_bank = mmc_shift & (banks - 1) & 0x0f;
        mmc_shift = 0x10;
    }
}

static void nothing() {}

int main(int argc, char **argv) {
    const char *image = nullptr, *logname = nullptr, *profname = nullptr, *dumpname = nullptr, *savename = nullptr;
    long frames = 600, from = 0;
    unsigned idle_lo = 1, idle_hi = 0;
    std::vector<unsigned> watch;
    struct Step { long frame; bool poke; unsigned address, value; };
    std::vector<Step> script;
    size_t step = 0;
    for (int i = 1; i < argc; i++) {
        std::string arg = argv[i];
        if (arg == "--frames") frames = atol(argv[++i]);
        else if (arg == "--from") from = atol(argv[++i]);
        else if (arg == "--pad") pad_state = strtoul(argv[++i], nullptr, 16);
        else if (arg == "--idle") sscanf(argv[++i], "%x-%x", &idle_lo, &idle_hi);
        else if (arg == "--log") logname = argv[++i];
        else if (arg == "--profile") profname = argv[++i];
        else if (arg == "--dump") dumpname = argv[++i];
        else if (arg == "--save") savename = argv[++i];
        else if (arg == "--apu") apu = fopen(argv[++i], "w");
        else if (arg == "--script") {
            FILE *lines = fopen(argv[++i], "r");
            if (!lines) { fprintf(stderr, "nth: no script\n"); return 1; }
            char line[200], what[20];
            while (fgets(line, sizeof line, lines)) {
                Step next = {0, false, 0, 0};
                if (sscanf(line, "%ld %19s %x %x", &next.frame, what, &next.address, &next.value) < 3) continue;
                next.poke = !strcmp(what, "poke");
                if (!next.poke) next.value = next.address;
                script.push_back(next);
            }
            fclose(lines);
        } else if (arg == "--watch") {
            char *text = argv[++i];
            for (char *part = strtok(text, ","); part; part = strtok(nullptr, ","))
                watch.push_back(strtoul(part, nullptr, 16));
        } else image = argv[i];
    }
    FILE *in = image ? fopen(image, "rb") : nullptr;
    if (!in) { fprintf(stderr, "nth: no image\n"); return 1; }
    uint8_t header[16];
    if (fread(header, 1, 16, in) != 16 || memcmp(header, "NES\x1a", 4)) { fprintf(stderr, "nth: not an iNES file\n"); return 1; }
    banks = header[4];
    prg.resize(banks * 0x4000);
    if (fread(prg.data(), 1, prg.size(), in) != prg.size()) { fprintf(stderr, "nth: short image\n"); return 1; }
    fclose(in);

    memset(cartram + 0x1f00, 0xff, 0x100);
    if (savename) {
        FILE *kept = fopen(savename, "rb");
        if (kept) { if (fread(cartram + 0x1f00, 1, 0x100, kept) != 0x100) fprintf(stderr, "nth: short save\n"); fclose(kept); }
    }
    FILE *log = logname ? fopen(logname, "w") : nullptr;
    static uint64_t prof[0x10000], times[0x10000];
    cpu = new mos6502(mem_read, mem_write, nothing);
    cpu->Reset();
    bool in_nmi = false;
    for (long frame = 0; frame < frames; frame++) {
        frame_start = total;
        now = frame;
        for (; step < script.size() && script[step].frame <= frame; step++) {
            if (script[step].poke) mem_write(script[step].address, script[step].value);
            else pad_state = script[step].value;
        }
        uint64_t target = total + 29780 + (frame & 1);
        uint64_t busy = 0, nmi = 0;
        data_writes = late_writes = last_write = 0;
        ppustatus |= 0x80;
        if (ppuctrl & 0x80) {
            cpu->NMI();
            total += 7;
            nmi += 7;
            in_nmi = true;
        }
        bool blank = true;
        while (total < target) {
            if (blank && total - frame_start >= VBLANK) { ppustatus &= 0x7f; blank = false; }
            uint16_t pc = cpu->pc;
            uint8_t opcode = mem_read(pc);
            uint64_t before = total;
            extra = 0;
            cpu->Run(1, total);
            total += extra;
            uint64_t spent = total - before;
            if (cpu->illegalOpcode) {
                fprintf(stderr, "nth: illegal opcode %02x at %04x, bank %d, frame %ld\n", opcode, pc, mmc_bank, frame);
                return 2;
            }
            if (frame >= from) { prof[pc] += spent; times[pc]++; }
            if (in_nmi) {
                nmi += spent;
                if (opcode == 0x40) in_nmi = false;
            } else if (pc < idle_lo || pc > idle_hi) busy += spent;
        }
        if (log) {
            fprintf(log, "%ld %llu %llu %llu %llu %llu", frame, (unsigned long long) busy, (unsigned long long) nmi,
                    (unsigned long long) data_writes, (unsigned long long) last_write, (unsigned long long) late_writes);
            for (unsigned a : watch) fprintf(log, " %d", mem_read(a));
            fprintf(log, "\n");
        }
    }
    if (log) fclose(log);
    if (apu) fclose(apu);
    if (profname) {
        FILE *out = fopen(profname, "w");
        for (int a = 0; a < 0x10000; a++)
            if (prof[a]) fprintf(out, "%04x %llu %llu\n", a, (unsigned long long) prof[a], (unsigned long long) times[a]);
        fclose(out);
    }
    if (savename) {
        FILE *kept = fopen(savename, "wb");
        fwrite(cartram + 0x1f00, 1, 0x100, kept);
        fclose(kept);
    }
    if (dumpname) {
        FILE *out = fopen(dumpname, "wb");
        fwrite(vram, 1, sizeof vram, out);
        fwrite(palette, 1, 32, out);
        fwrite(oam, 1, 256, out);
        fputc(ppuctrl, out);
        fputc(ppumask, out);
        fclose(out);
    }
    return 0;
}
