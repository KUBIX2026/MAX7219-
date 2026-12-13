# Biblioteca C del MAX7219

## 1. Descripción

La biblioteca `firmware/max7219.h` permite controlar la matriz LED
de 8 × 32 píxeles desde el procesador FemtoRV32.

La implementación contiene dos interfaces:

- API de alto nivel: `kubix_led_*`.
- API gráfica de bajo nivel: `max7219_*`.

## 2. Integración

La implementación debe habilitarse en una única unidad de compilación.

```c
#define KUBIX_MAX7219_IMPLEMENTATION
#include "max7219.h"
```

En los demás archivos únicamente se incluye:

```c
#include "max7219.h"
```

La ruta de inclusión debe ajustarse a la estructura del proyecto.

La biblioteca requiere `cycles()` de LIBFEMTORV32,
libgcc y los segmentos de datos y BSS inicializados.

## 3. Funciones generales

| Función | Descripción |
|---|---|
| `kubix_led_init()` | Inicializa el estado visual de la biblioteca. |
| `kubix_led_service()` | Actualiza la pantalla desde el bucle principal. |
| `kubix_led_menu()` | Restablece el estado visual y muestra KUBIX. |

Debe llamarse al servicio frecuentemente desde el bucle principal.
Las funciones de eventos no deben ejecutarse desde una ISR.

## 4. Pong

| Función | Descripción |
|---|---|
| `kubix_led_pong_start(left, right)` | Inicia el marcador. |
| `kubix_led_pong_score(left, right)` | Actualiza el marcador. |
| `kubix_led_pong_goal(left, right)` | Actualiza el marcador y muestra el evento de gol. |

Los parámetros corresponden al marcador real de cada jugador.

## 5. Snake

| Función | Descripción |
|---|---|
| `kubix_led_snake_start(length, apples)` | Inicializa la pantalla del juego. |
| `kubix_led_snake_update(length, apples)` | Actualiza longitud y manzanas. |
| `kubix_led_snake_apple(length, apples)` | Muestra el evento de manzana recogida. |

## 6. Galaga / Space Invaders

| Función | Descripción |
|---|---|
| `kubix_led_space_start(lives, level)` | Inicializa vidas y nivel. |
| `kubix_led_space_update(lives, level)` | Actualiza vidas y nivel. |
| `kubix_led_space_enemy(lives, level)` | Muestra el evento de enemigo eliminado. |
| `kubix_led_space_wave(lives, level)` | Muestra el evento de nueva oleada. |
| `kubix_led_space_life_lost(lives, level)` | Indica pérdida de vida o derrota. |

## 7. Breakout

| Función | Descripción |
|---|---|
| `kubix_led_breakout_start(lives, level)` | Inicializa vidas y nivel. |
| `kubix_led_breakout_update(lives, level)` | Actualiza la información. |
| `kubix_led_breakout_level(lives, level)` | Muestra el cambio de nivel. |
| `kubix_led_breakout_life_lost(lives, level)` | Indica pérdida de vida o derrota. |

## 8. Tetris

| Función | Descripción |
|---|---|
| `kubix_led_tetris_start(score)` | Inicializa el puntaje. |
| `kubix_led_tetris_intro()` | Muestra la imagen introductoria. |
| `kubix_led_tetris_score(score)` | Actualiza el puntaje. |
| `kubix_led_tetris_lines(score)` | Muestra el evento de línea completada. |
| `kubix_led_tetris_level(score)` | Muestra el cambio de nivel. |

## 9. Road Fighter

| Función | Descripción |
|---|---|
| `kubix_led_road_start(seconds, speed, fuel_pct)` | Inicializa tiempo, velocidad y combustible. |
| `kubix_led_road_update(seconds, speed, fuel_pct)` | Actualiza los datos del vehículo. |
| `kubix_led_road_crash()` | Muestra un choque no terminal. |
| `kubix_led_road_crash_end()` | Muestra un choque terminal. |
| `kubix_led_road_finish()` | Indica finalización de la carrera. |
| `kubix_led_road_timeout()` | Indica agotamiento del tiempo. |
| `kubix_led_road_no_fuel()` | Indica agotamiento del combustible. |

El tiempo se recibe en segundos y el combustible como porcentaje
entre 0 y 100. La pantalla alterna entre tiempo y velocidad/combustible
cada dos segundos.

## 10. Eventos comunes

| Función | Descripción |
|---|---|
| `kubix_led_win()` | Victoria persistente. |
| `kubix_led_game_over()` | Derrota persistente. |
| `kubix_led_record()` | Nuevo récord. |
| `kubix_led_hit()` | Evento de acierto. |
| `kubix_led_miss()` | Evento de fallo. |

Los eventos temporales duran 1000 ms por defecto.
Los eventos terminales permanecen hasta el siguiente inicio
de un juego o retorno al menú.

## 11. API gráfica de bajo nivel

| Función | Descripción |
|---|---|
| `max7219_init()` | Reinicia el estado gráfico. |
| `max7219_clear()` | Limpia la imagen normal en memoria. |
| `max7219_pixel(x, y, on)` | Modifica un píxel. |
| `max7219_show_image(image)` | Carga una imagen de 8 filas y 4 bytes por fila. |
| `max7219_show_text(text)` | Genera texto de hasta 8 caracteres. |
| `max7219_show_number(score)` | Genera un número de hasta 8 cifras. |
| `max7219_show_score(left, right)` | Genera un marcador de dos jugadores. |
| `max7219_snake(length, apples)` | Genera la información de Snake. |
| `max7219_galaga(lives, level)` | Genera vidas y nivel. |
| `max7219_breakout(lives, level)` | Genera vidas y nivel. |
| `max7219_road_time(seconds)` | Genera el tiempo de carrera. |
| `max7219_road_speed(speed, fuel_percent)` | Genera velocidad y combustible. |
| `max7219_road_update(seconds, speed, fuel_percent, now_ms)` | Gestiona la alternancia de páginas. |
| `max7219_show_event(event, now_ms, duration_ms)` | Superpone una imagen de evento. |
| `max7219_clear_event()` | Elimina la imagen superpuesta. |
| `max7219_service(now_ms)` | Envía como máximo una fila pendiente. |

## 12. Funcionamiento no bloqueante

La biblioteca conserva una imagen normal y un registro de las
filas previamente transmitidas.

El servicio comprueba INIT_DONE y BUSY mediante MMIO.
Si el periférico está disponible, transmite como máximo una fila
modificada o pendiente de validación y retorna inmediatamente.

No realiza espera activa por la finalización de la transmisión SPI.

## 13. Parámetros configurables

| Macro | Valor por defecto | Descripción |
|---|---|---|
| `KUBIX_LED_CPU_HZ` | 27000000 | Frecuencia real del procesador en Hz. |
| `KUBIX_LED_EVENT_MS` | 1000 | Duración de eventos temporales. |
| `MAX7219_REVERSE_MODULES` | 0 | Invierte el orden de los módulos. |
| `MAX7219_REVERSE_BITS` | 0 | Invierte los bits dentro de cada byte. |
| `MAX7219_REVERSE_ROWS` | 0 | Invierte el orden de las filas. |

Los parámetros de orientación deben comprobarse sobre la matriz física.

## 14. Referencias internas

- [Código fuente de la biblioteca](../firmware/max7219.h)
- [Interfaz MMIO](interfaz_mmio.md)
- [Implementación RTL](../rtl/)
