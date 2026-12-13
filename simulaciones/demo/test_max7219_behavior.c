/* MAX7219: directed native tests. No real MMIO, no changes to KUBIX RTL. */
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#define MAX7219_HOST_TEST
#define KUBIX_MAX7219_IMPLEMENTATION
#include "max7219.h"

uint64_t cycles(void) { return 0; }

static uint32_t status, lo, hi;
static unsigned stage, count, seen;
static uint64_t actual[8];
static const uint64_t blank[8] = {
    0x0100010001000100ULL, 0x0200020002000200ULL,
    0x0300030003000300ULL, 0x0400040004000400ULL,
    0x0500050005000500ULL, 0x0600060006000600ULL,
    0x0700070007000700ULL, 0x0800080008000800ULL
};
static const uint64_t goal[8] = {
    0x01e8017d01e40155ULL, 0x02f2024102240255ULL,
    0x03e1034103240355ULL, 0x04f4044104240455ULL,
    0x05f8055d05240555ULL, 0x06c0064506240655ULL,
    0x07e8074507240700ULL, 0x08f2087d08e70855ULL
};
static const uint64_t road_time[8] = {
    0x0130010001000100ULL, 0x02480239020302b8ULL,
    0x0384032b031003a0ULL, 0x04a40429040304b8ULL,
    0x0594052905120508ULL, 0x0684063b068306b8ULL,
    0x0748070007000700ULL, 0x0830080008000800ULL
};
static const uint64_t road_speed[8] = {
    0x0100010001200100ULL, 0x02a1023b02af021fULL,
    0x03ab030a03a90300ULL, 0x04a1043a04af041fULL,
    0x05a9052205a90500ULL, 0x064306bb06a9069fULL,
    0x07000700072f0780ULL, 0x0800080008200800ULL
};

uint32_t max7219_test_read(uint32_t addr) {
    assert(addr == KUBIX_MAX7219_STATUS);
    return status;
}
void max7219_test_write(uint32_t addr, uint32_t value) {
    assert((status & (KUBIX_MAX7219_BUSY | KUBIX_MAX7219_INIT_DONE)) == KUBIX_MAX7219_INIT_DONE);
    if (stage == 0) {
        assert(addr == KUBIX_MAX7219_DATA_LO); lo = value; stage = 1;
    } else if (stage == 1) {
        assert(addr == KUBIX_MAX7219_DATA_HI); hi = value; stage = 2;
    } else {
        assert(addr == KUBIX_MAX7219_CONTROL && value == KUBIX_MAX7219_START);
        unsigned row = hi >> 24;
        assert(row >= 1 && row <= 8);
        assert(((hi >> 8) & 255u) == row && (lo >> 24) == row && ((lo >> 8) & 255u) == row);
        assert(!(seen & (1u << (row-1))));
        seen |= 1u << (row-1);
        actual[row-1] = ((uint64_t)hi << 32) | lo;
        ++count; stage = 0;
    }
}
static void check(uint32_t now, const uint64_t expected[8], unsigned mask) {
    unsigned before = count, wanted = 0;
    seen = 0;
    for (unsigned i = 0; i < 8; ++i) {
        unsigned old = count;
        max7219_service(now);
        assert(stage == 0 && count - old <= 1);
    }
    assert(seen == mask);
    for (unsigned i = 0; i < 8; ++i) {
        if (mask & (1u << i)) { ++wanted; assert(actual[i] == expected[i]); }
    }
    assert(count - before == wanted);
}
static unsigned diff(const uint64_t a[8], const uint64_t b[8]) {
    unsigned m = 0;
    for (unsigned i = 0; i < 8; ++i) if (a[i] != b[i]) m |= 1u << i;
    return m;
}
int main(void) {
    uint64_t normal[8];
    for (unsigned i = 0; i < 8; ++i) normal[i] = blank[i];
    max7219_init();
    status = 0; check(0, blank, 0);
    status = KUBIX_MAX7219_INIT_DONE | KUBIX_MAX7219_BUSY; check(0, blank, 0);
    status = KUBIX_MAX7219_INIT_DONE; check(0, blank, 255);
    puts("PASS 1: INIT_DONE / BUSY / eight initial rows");
    check(1, blank, 0); puts("PASS 2: unchanged image, zero transmissions");
    max7219_pixel(0, 2, 1); normal[2] = 0x0380030003000300ULL;
    check(2, normal, 4); check(3, normal, 0);
    puts("PASS 3: single pixel, only row 3 transmitted");
    status |= KUBIX_MAX7219_BUSY;
    max7219_pixel(31, 7, 1); normal[7] = 0x0800080008000801ULL;
    check(4, normal, 0);
    status = KUBIX_MAX7219_INIT_DONE; check(5, normal, 128);
    puts("PASS 4: BUSY defers pending row without losing it");
    max7219_show_event(MAX7219_EVT_GOAL, 100, 1000);
    check(100, goal, 255);
    max7219_pixel(0, 2, 0); normal[2] = blank[2];
    check(1099, goal, 0);
    puts("PASS 5: GOAL remains visible at 999 ms; background updated");
    check(1100, normal, 255); check(1101, normal, 0);
    puts("PASS 6: GOAL expires at 1000 ms; updated background restored");
    max7219_show_event(MAX7219_EVT_GOAL, UINT32_MAX-49u, 100);
    check(UINT32_MAX-49u, goal, 255); check(49, goal, 0); check(50, normal, 255);
    puts("PASS 7: 32-bit millisecond counter wraparound");
    max7219_show_event(MAX7219_EVT_GOAL, 200, 0);
    check(200, goal, 255);
    max7219_show_event(MAX7219_EVT_CRASH, 201, 100);
    check(10000, goal, 0); max7219_clear_event(); check(10001, normal, 255);
    puts("PASS 8: persistent event, explicit clear and priority");
    max7219_init(); max7219_road_update(85, 120, 75, 20000);
    check(20000, road_time, 255);
    max7219_road_update(85, 120, 75, 21999); check(21999, road_time, 0);
    max7219_road_update(85, 120, 75, 22000); check(22000, road_speed, diff(road_time, road_speed));
    max7219_road_update(85, 120, 75, 24000); check(24000, road_time, diff(road_speed, road_time));
    puts("PASS 9: Road Fighter page switching at 2000 ms");
    printf("MAX7219 BEHAVIOR: 9/9 PASS (%u row transmissions)\n", count);
    return 0;
}
