# MAX7219 — KUBIX

## Pantalla LED auxiliar para consola de videojuegos

Proyecto de Electrónica Digital.

El periférico MAX7219 permite controlar una matriz LED
monocromática de 8 × 32 píxeles, utilizada como pantalla
auxiliar de la consola KUBIX para visualizar marcadores,
niveles, mensajes y eventos de los videojuegos.


# 1. Introducción y Especificaciones del Hardware

Este sistema de visualización está diseñado para mostrar información dinámica y telemetría de juegos en tiempo real (marcador y animaciones de "GOL!" en Pong, barras de combustible y estado en juegos de carreras). La pantalla consiste en **cuatro módulos de matriz LED de 8 × 8 encadenados en cascada** (resolución total de 32 × 8 píxeles, monocromática en color rojo), controlados centralmente por el circuito integrado **MAX7219** mediante un bus serie síncrono.


| Parámetro | Especificación |
|---|---|
| Resolución | 8 × 32 píxeles |
| Controladores | 4 MAX7219 en cascada |
| Comunicación | SPI |
| Señales | DIN, CLK y CS |
| Reloj del sistema | 27 MHz |
| Frecuencia SPI nominal | 1,35 MHz |
| Trama de transmisión | 64 bits |
| Consumo maximo de corriente | 320 mA – 1 A |
| Lenguaje HDL | Verilog |
| Software | C |
| Procesador de integración | FemtoRV32 |
| Dirección MMIO | 0x004A0000 |
| FPGA objetivo | Tang Nano 9K |

![Conexión del microcontrolador al MAX7219](diagramas/temporizacion/conexion-spi.png)

| Señal del controlador | Pin del primer MAX7219 | Función |
| --- | --- | --- |
| `MOSI` | `DIN` | Datos de entrada, bit más significativo primero. |
| `SCK` | `CLK` | Reloj; el chip toma `DIN` en el flanco ascendente. |
| GPIO de salida | `CS` / `LOAD` | En bajo se desplazan bits; el flanco ascendente carga los registros. |
| Alimentación | `VCC`, `GND` | Alimentación y tierra común según el módulo utilizado. |

`DOUT` del primer chip se conecta a `DIN` del siguiente. `CLK` y `CS/LOAD` se distribuyen a todos los chips. No se conecta `MISO` porque el MAX7219 no devuelve datos. 


## 2. Arquitectura del sistema

El periférico está compuesto por cuatro módulos RTL
encargados de la inicialización, recepción de datos
desde el procesador y transmisión hacia la matriz LED.

## Diagrama de Caja Negra e Interfaz de Señales


El controlador (FPGA) actúa como maestro del bus SPI. Dado que la lógica del controlador opera a 3.3 V (LVCMOS) y los módulos MAX7219 requieren un umbral de alto de al menos 3.5 V cuando se alimentan con 5.0 V, las señales se canalizan a través de un **conversor de niveles lógicos (Logic Level Shifter)**.

El sistema de visualización se abstrae como un módulo de control donde la lógica del juego y las señales de alimentación entran al controlador, el cual procesa la información y la proyecta en la matriz física de $32 \times 8$ LEDs.

```mermaid
graph LR
    subgraph Entradas ["Entradas del Sistema"]
        E1["Eventos de Juego<br>(Score, GOL!, Gasolina, Marcha)"]
        E2["Señales Control SPI<br>(CLK, CS/LOAD, DIN)"]
        E3["Líneas de Alimentación<br>(3.3V, 5.0V, GND)"]
    end

    subgraph BlackBox ["MÓDULO CONTROLADOR MAX7219 (Caja Negra)"]
        CB["Controlador SPI +<br> Level Shifter +<br> MAX7219"]
    end

    subgraph Salida ["Salida Física"]
        S1["Matriz de LEDs Rojos<br>32 x 8 Píxeles (256 LEDs)"]
    end

    E1 -->|Indicadores juego| CB
    E2 -->|Sincronización y Carga| CB
    E3 -->|Energía| CB
    CB -->|Matriz Dinámica| S1
```

## Interfaz y Conexión de Señales

| Señal Controlador | Pin Shifter (IN) | Pin Shifter (OUT) | Pin Primer MAX7219 | Dirección | Función y Descripción |
| --- | --- | --- | --- | --- | --- |
| `MOSI` | `A1` (3.3 V) | `B1` (5.0 V) | `DIN` | Entrada | Datos serie enviados bit a bit, MSB primero. |
| `SCK` | `A2` (3.3 V) | `B2` (5.0 V) | `CLK` | Entrada | Reloj serie. Captura `DIN` en flanco de subida. |
| `GPIO_CS` | `A3` (3.3 V) | `B3` (5.0 V) | `CS` / `LOAD` | Entrada | Habilita carga. En alto transfiere el registro al display. |
| `+3.3V` | `VCCA` | -- | -- | Alimentación | Referencia lógica del lado del controlador. |
| `+5.0V` | `VCCB` | -- | `VCC` | Alimentación | Alimentación principal de los MAX7219 y matriz de LEDs. |
| `GND` | `GND` | `GND` | `GND` | Salida/Ref | Tierra común de todo el sistema. |


# Comando de 16 bits y registros

![Formato del frame de 16 bits del MAX7219](docs/assets/frame-16-bits.png)

| Bits | Contenido |
| --- | --- |
| `D15–D12` | Sin uso (*don't care*); normalmente se envían como `0000`. |
| `D11–D8` | Dirección de registro (4 bits). |
| `D7–D0` | Dato de 8 bits. |

Por comodidad se envían **dos bytes**: primero la dirección `0x0R`, después el dato `0xVV`. Por ejemplo, `0x01 0xA0` escribe `10100000₂` en el registro de dígito 1. Los registros 1 a 8 controlan las ocho posiciones de barrido; con `decode mode = 0`, cada bit del dato enciende o apaga un LED de esa posición. Según el módulo, esa posición puede verse como fila o columna.

| Dirección | Registro | Uso |
| --- | --- | --- |
| `0x00` | No-op | Mantiene sin cambios ese chip durante una transferencia en cascada. |
| `0x01`–`0x08` | Digit 0–7 | Ocho grupos de LEDs en modo sin decodificación. |
| `0x09` | Decode Mode | `0x00`: control directo de puntos. |
| `0x0A` | Intensity | Brillo `0x00`–`0x0F`. |
| `0x0B` | Scan Limit | `0x07`: ocho posiciones activas. |
| `0x0C` | Shutdown | `0x00`: apagado; `0x01`: funcionamiento normal. |
| `0x0F` | Display Test | `0x00`: prueba desactivada; `0x01`: todos los LED en prueba. |




### Diagrama de bloques

[Carpeta del diagrama de bloques](diagramas/bloques/)

Pendiente de incorporar el diagrama definitivo.

### Diagrama de flujo

![Carpeta del diagrama de flujo](diagramas/flujo/)

Pendiente de incorporar el diagrama definitivo.

### Máquinas de estados

El diseño implementa tres máquinas de estados:

- Transmisor SPI.
- Secuenciador de inicialización.
- Controlador del periférico MMIO.

![Diagramas de estados](diagramas/estados/)

### Diagramas de temporización

![Diagramas de temporización SPI](diagramas/temporizacion/arquitectura-fpga-max7219.png)

## 3. Implementación RTL

| Archivo | Función |
|---|---|
| [peripheral_max7219.v](rtl/peripheral_max7219.v) | Módulo superior e interfaz MMIO |
| [SECUENCIADOR.v](rtl/SECUENCIADOR.v) | Inicialización automática de los MAX7219 |
| [TX_SPI.v](rtl/TX_SPI.v) | Transmisión serial de tramas de 64 bits |
| [BIT_TICK_GEN.v](rtl/BIT_TICK_GEN.v) | Generación de pulsos de temporización |
| [Makefile](rtl/Makefile) | Simulación y síntesis independiente |

## 4. Interfaz MMIO

| Registro | Dirección | Función |
|---|---|---|
| DATA_LO | 0x004A0000 | 32 bits inferiores de la trama |
| DATA_HI | 0x004A0004 | 32 bits superiores de la trama |
| CONTROL | 0x004A0008 | Inicio de transmisión |
| STATUS | 0x004A000C | Estado del periférico |

### Registro STATUS

| Bit | Señal |
|---|---|
| 0 | BUSY |
| 1 | INIT_DONE |
| 2 | DONE |

## 5. Biblioteca de software

La biblioteca [max7219.h](firmware/max7219.h)
contiene las funciones gráficas y de control de eventos
para los siguientes videojuegos:

- Pong
- Snake
- Galaga / Space Invaders
- Breakout
- Tetris
- Road Fighter

Permite visualizar marcadores, mensajes, imágenes
monocromáticas y eventos temporales.

## 6. Simulaciones

### Herramientas

- OSS CAD Suite
- Icarus Verilog
- GTKWave
- Yosys
- GNU Make

### Simulación funcional

Desde la raíz del repositorio:

```bash
make -C rtl sim
```

### Simulación post-síntesis Gowin

```bash
make -C rtl sim_post_syn
```

### Visualización de señales

```bash
make -C rtl waves
```

### Resultados

| Prueba | Resultado |
|---|---|
| Simulación funcional | 24/24 PASS |
| Simulación post-síntesis | 24/24 PASS |
| Bits verificados por prueba | 1536 |
| Problemas estructurales | 0 |

Las pruebas verifican 14 tramas de inicialización,
2 tramas de prueba MMIO y 8 tramas de una imagen completa.

- [Testbench](simulaciones/testbench/)
- [Resultados funcionales](simulaciones/funcional/)
- [Resultados post-síntesis](simulaciones/post_sintesis/)
- [Bancos de pruebas de integración](simulaciones/integracion_soc/)


### Validación de la biblioteca C

| Prueba | Resultado |
|---|---|
| Comportamiento de la biblioteca | 9/9 PASS |
| Transmisiones de filas verificadas | 82 |
| Demo gráfica | 208/208 PASS |
| Imágenes verificadas | 26 |

[Instrucciones para reproducir las pruebas](simulaciones/demo/README.md)

![Catálogo gráfico MAX7219](simulaciones/demo/max7219_demo_catalogo_recibido.png)

## 7. Recursos de síntesis

Resultados del periférico independiente mediante Yosys
y síntesis Gowin:

| Recurso | Cantidad |
|---|---:|
| LUT1 | 69 |
| LUT2 | 18 |
| LUT3 | 24 |
| LUT4 | 106 |
| Flip-flops | 234 |
| ALU | 18 |
| Celdas totales | 632 |

La ocupación física definitiva depende del proceso
de implementación en la FPGA.

## 8. Integración con KUBIX

Repositorio general:

https://github.com/KUBIX2026/KUBIX

Entrega de los módulos RTL y la biblioteca C:

https://github.com/KUBIX2026/KUBIX/pull/27

La integración local del periférico en el SOC fue
sintetizada correctamente.

La simulación funcional de la última versión del SOC,
la asignación de pines y la validación física conjunta
se encuentran pendientes.

## 9. Estado del desarrollo

- [x] Diseño RTL.
- [x] Interfaz MMIO.
- [x] Inicialización automática.
- [x] Transmisión SPI.
- [x] Biblioteca C.
- [x] Simulación funcional.
- [x] Simulación post-síntesis.
- [x] Síntesis del SOC con el periférico.
- [ ] Incorporación de los diagramas definitivos.
- [ ] Validación física conjunta.

## 10. Histórico del proyecto

Las versiones preliminares, planificación y documentos
de desarrollo se conservan en:

[Histórico del proyecto](historico/version_preliminar/)

## 11. Integrantes

Equipo MAX7219 — KUBIX.

## 12. Documentación técnica

[Consultar documentación técnica](docs/README.md)
