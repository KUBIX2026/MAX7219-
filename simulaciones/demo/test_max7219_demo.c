
#include <assert.h>
#include <stdio.h>
#include <stdint.h>
#include <inttypes.h>

#define MAX7219_HOST_TEST
#define KUBIX_MAX7219_IMPLEMENTATION
#include "max7219.h"

uint64_t cycles(void) { return 0; }

static uint32_t lo, hi;
static unsigned stage, frames;

uint32_t max7219_test_read(uint32_t addr)
{
    assert(addr == KUBIX_MAX7219_STATUS);
    return KUBIX_MAX7219_INIT_DONE;
}

void max7219_test_write(uint32_t addr, uint32_t value)
{
    if (stage == 0) {
        assert(addr == KUBIX_MAX7219_DATA_LO);
        lo = value;
        stage = 1;
    } else if (stage == 1) {
        assert(addr == KUBIX_MAX7219_DATA_HI);
        hi = value;
        stage = 2;
    } else {
        assert(addr == KUBIX_MAX7219_CONTROL);
        assert(value == KUBIX_MAX7219_START);

        printf("%016" PRIx64 "\n",
               ((uint64_t)hi << 32) | lo);

        frames++;
        stage = 0;
    }
}

static void render(uint32_t now)
{
    unsigned before = frames;

    for (unsigned i = 0; i < 8; i++)
        max7219_service(now);

    assert(stage == 0);
    assert(frames - before == 8);
}

// Mostrar una imagen de evento
static void test_event(max7219_event_t event)
{
    max7219_init();

    max7219_show_event(event, 0, 0);

    render(0);
}

int main(void)
{
    // 1. PONG
    max7219_init();
    max7219_show_score(3, 2);
    render(0);

    // 2. SNAKE
    max7219_init();
    max7219_snake(15, 3);
    render(0);

    // 3. GALAGA
    max7219_init();
    max7219_galaga(3, 2);
    render(0);

    // 4. BREAKOUT
    max7219_init();
    max7219_breakout(2, 4);
    render(0);

    // 5. ROAD FIGHTER: TIEMPO
    max7219_init();
    max7219_road_time(85);
    render(0);

    // 6. ROAD FIGHTER: VELOCIDAD
    max7219_init();
    max7219_road_speed(120, 75);
    render(0);

    // 7. NUMEROS
    max7219_init();
    max7219_show_number(1250);
    render(0);

    // 8. TEXTO
    max7219_init();
    max7219_show_text("KUBIX");
    render(0);

    // 9-26. IMAGENES DE EVENTOS
    test_event(MAX7219_EVT_GOAL);
    test_event(MAX7219_EVT_SNAKE_LOSE);
    test_event(MAX7219_EVT_HIT);
    test_event(MAX7219_EVT_MISS);
    test_event(MAX7219_EVT_WIN);
    test_event(MAX7219_EVT_GALAGA_LOSE);
    test_event(MAX7219_EVT_NEW_WAVE);
    test_event(MAX7219_EVT_FINISH);
    test_event(MAX7219_EVT_CRASH);
    test_event(MAX7219_EVT_TIMEOUT);
    test_event(MAX7219_EVT_FUEL);
    test_event(MAX7219_EVT_RECORD);
    test_event(MAX7219_EVT_TETRIS);
    test_event(MAX7219_EVT_LEVEL);
    test_event(MAX7219_EVT_LINE);
    test_event(MAX7219_EVT_MENU);
    test_event(MAX7219_EVT_APPLE);
    test_event(MAX7219_EVT_ALIEN);

    return 0;
}
