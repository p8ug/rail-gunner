// keys: the C64 version's input.poll() against a model of CIA 1's wiring,
// for tests/c64_input_test.py.  No emulator is needed: the 6502 is
// tools/gametank/mos6502, and the only hardware that poll() reads is CIA 1.
//
//     keys PROGRAM.prg POLL STALE FORCED < cases
//
// POLL, STALE and FORCED are addresses in hex (input.poll, input.stale,
// input.forced, from the .vice-mon-list).  A case is a line of hex numbers:
// the joystick in port 2 (bit 0 up, 1 down, 2 left, 3 right, 4 fire), the
// joystick in port 1 (the same bits), then the keys that are down, each as
// row * 8 + column of the keyboard's matrix.  For each case keys prints what
// poll() returned, in hex, on a line of its own.
//
// The model: port A's eight lines (the rows, written by the program: KERNAL's
// $ff in the direction register, all outputs) and port B's eight (the
// columns, inputs with pull-ups).  A key that is down joins its row's line and
// its column's line; the joystick in port 2 pulls port A's lines low, the one
// in port 1 port B's.  Lines that are joined, through as many keys as there
// are, are one: low when any of them is pulled low.  That is how a real
// keyboard ghosts, and why a held joystick selects rows of its own.  A read of
// either port gives the levels of its lines.
//
// Build:  c++ -O2 -std=c++17 -o keys keys.cpp ../gametank/mos6502/mos6502.cpp

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <sstream>
#include <string>
#include <vector>
#include <iostream>
#include "../gametank/mos6502/mos6502.h"

static uint8_t mem[65536];
static uint8_t portA = 0xff;            // what the program wrote to $dc00
static uint8_t joy1, joy2;              // the joysticks, a bit is 1 when held
static std::vector<int> down;           // the keys, row * 8 + column

// The levels of the 16 lines: bits 0-7 port A, 8-15 port B (1 is high).
static uint16_t levels() {
    bool low[16];
    for (int i = 0; i < 8; i++) {
        low[i] = !(portA >> i & 1) || (joy2 >> i & 1);
        low[8 + i] = joy1 >> i & 1;
    }
    for (bool changed = true; changed;) {
        changed = false;
        for (int key : down) {
            int row = key >> 3, column = 8 + (key & 7);
            if (low[row] != low[column]) {
                low[row] = low[column] = true;
                changed = true;
            }
        }
    }
    uint16_t lines = 0;
    for (int i = 0; i < 16; i++)
        if (!low[i]) lines |= 1 << i;
    return lines;
}

static uint8_t mem_read(uint16_t address) {
    if (address == 0xdc00) return levels() & 0xff;
    if (address == 0xdc01) return levels() >> 8;
    return mem[address];
}

static void mem_write(uint16_t address, uint8_t value) {
    if (address == 0xdc00) portA = value;
    mem[address] = value;
}

static void nothing() {}

int main(int argc, char **argv) {
    if (argc != 5) {
        fprintf(stderr, "usage: keys PROGRAM.prg POLL STALE FORCED < cases\n");
        return 2;
    }
    FILE *file = fopen(argv[1], "rb");
    if (!file) { perror(argv[1]); return 1; }
    uint8_t head[2];
    if (fread(head, 1, 2, file) != 2) { fprintf(stderr, "keys: %s is empty\n", argv[1]); return 1; }
    uint16_t load = head[0] | head[1] << 8;
    size_t size = fread(mem + load, 1, 65536 - load, file);
    fclose(file);
    if (!size) { fprintf(stderr, "keys: %s has no program\n", argv[1]); return 1; }
    uint16_t poll = strtoul(argv[2], nullptr, 16);
    uint16_t stale = strtoul(argv[3], nullptr, 16);
    uint16_t forced = strtoul(argv[4], nullptr, 16);
    const uint16_t BACK = 0xfff0;       // where poll() returns to: the end of a case

    mos6502 cpu(mem_read, mem_write, nothing);
    std::string line;
    while (std::getline(std::cin, line)) {
        std::istringstream words(line);
        unsigned value;
        std::vector<unsigned> numbers;
        while (words >> std::hex >> value) numbers.push_back(value);
        if (numbers.size() < 2) continue;
        joy2 = numbers[0];
        joy1 = numbers[1];
        down.assign(numbers.begin() + 2, numbers.end());
        portA = 0xff;
        mem[stale] = 0;
        mem[forced] = 0;
        // a JSR from BACK - 3: the return address on the stack is BACK - 1
        cpu.sp = 0xfd;
        mem[0x01fd] = (BACK - 1) >> 8;
        mem[0x01fc] = (BACK - 1) & 0xff;
        cpu.sp = 0xfb;
        cpu.status = 0x24;
        cpu.pc = poll;
        uint64_t cycles = 0;
        for (long steps = 0; cpu.pc != BACK; steps++) {
            if (steps > 100000 || cpu.illegalOpcode) {
                fprintf(stderr, "keys: poll() did not return (at %04x)\n", cpu.pc);
                return 1;
            }
            cpu.Run(1, cycles);
        }
        printf("%02x\n", cpu.A);
    }
    return 0;
}
