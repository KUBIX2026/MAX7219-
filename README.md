# MAX7219 — KUBIX

## Pantalla LED auxiliar para consola de videojuegos

Proyecto de Electrónica Digital.

El periférico MAX7219 permite controlar una matriz LED
monocromática de 8 × 32 píxeles, utilizada como pantalla
auxiliar de la consola KUBIX para visualizar marcadores,
niveles, mensajes y eventos de los videojuegos.

![Conexión del microcontrolador al MAX7219](diagramas/temporizacion/matriz_sim.png)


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

![Formato del frame de 16 bits del MAX7219](diagramas/temporizacion/frame-16-bits.png)

| Bits | Contenido |
| --- | --- |
| `D15–D12` | Sin uso (*don't care*); normalmente se envían como `0000`. |
| `D11–D8` | Dirección de registro (4 bits). |
| `D7–D0` | Dato de 8 bits. |

| Dirección | Registro | Uso |
| --- | --- | --- |
| `0x00` | No-op | Mantiene sin cambios ese chip durante una transferencia en cascada. |
| `0x01`–`0x08` | Digit 0–7 | Ocho grupos de LEDs en modo sin decodificación. |
| `0x09` | Decode Mode | `0x00`: control directo de puntos. |
| `0x0A` | Intensity | Brillo `0x00`–`0x0F`. |
| `0x0B` | Scan Limit | `0x07`: ocho posiciones activas. |
| `0x0C` | Shutdown | `0x00`: apagado; `0x01`: funcionamiento normal. |
| `0x0F` | Display Test | `0x00`: prueba desactivada; `0x01`: todos los LED en prueba. |


## Diseño del controlador

El periférico está formado por cuatro módulos:

- **CONTROL MMIO** (dentro de `peripheral_max7219.v`): recibe las órdenes del procesador y decide qué trama llega al transmisor.
- **SECUENCIADOR:** después del reset envía automáticamente los 14 comandos de inicialización de los MAX7219.
- **TX_SPI:** transmite cada trama de 64 bits bit a bit por `SDOUT`, sincronizada con `SCLK` y controlando `CS`.
- **BIT_TICK_GEN:** genera el pulso `+bit` (`BIT_TICK` en el código), que marca el ritmo de la transmisión.

<img src="diagramas/bloques/Bloques.png" width="900" alt="Diagrama de bloques general del periférico MAX7219">

**Funcionamiento:**

1. Al encender, el CONTROL MMIO está en `INIT` y deja que el SECUENCIADOR use el TX_SPI para enviar los 14 comandos de inicialización.
2. Cuando el SECUENCIADOR termina, activa `DONE_SEQ` y el CONTROL MMIO pasa a `IDLE`.
3. El procesador escribe la trama en `DATA_LO` y `DATA_HI` y escribe `1` en `CONTROL`.
4. El CONTROL MMIO entrega la trama `{DATA_HI, DATA_LO}` al TX_SPI, espera `DONE_TX` y marca `DONE` en el registro `STATUS`.

| Señal | Origen → Destino | Función |
| --- | --- | --- |
| `DATA_TX[63:0]` | SECUENCIADOR / CONTROL MMIO → TX_SPI | Trama de 64 bits que se va a enviar. |
| `START_TX` | SECUENCIADOR / CONTROL MMIO → TX_SPI | Pulso que inicia la transmisión de una trama. |
| `DONE_TX` | TX_SPI → CONTROL MMIO y SECUENCIADOR | Indica que la trama terminó de enviarse. |
| `DONE_SEQ` | SECUENCIADOR → CONTROL MMIO | Indica que terminó la inicialización. |
| `+bit` (`BIT_TICK`) | BIT_TICK_GEN → TX_SPI | Pulso que marca cada medio periodo de `SCLK`. |
| `SDOUT` | TX_SPI → MAX7219 | Datos serie, bit más significativo primero. |
| `SCLK` | TX_SPI → MAX7219 | Reloj serie; el MAX7219 lee el dato en el flanco de subida. |
| `CS` | TX_SPI → MAX7219 | En bajo se reciben los bits; en el flanco de subida los chips cargan la palabra recibida. |

### Consideraciones de diseño

- **Trama de 64 bits:** cada MAX7219 recibe palabras de 16 bits y hay 4 módulos en cascada, por lo que cada trama tiene 4 × 16 = 64 bits.
- **Ritmo de transmisión:** `BIT_TICK_GEN` genera un pulso cada `TICK_CYCLES = 10` ciclos de reloj. Cada bit necesita dos pulsos (uno para bajar `SCLK` y otro para subirlo); con el reloj de 27 MHz, `SCLK` queda en 27 MHz / 20 = 1,35 MHz.
- **Máquinas de estado tipo Moore:** las salidas de cada máquina dependen solo del estado actual.
- **Comandos de inicialización:** cada comando se repite en los cuatro módulos.

| Comando | Palabra de 16 bits | Función |
| --- | --- | --- |
| P1 | `0x0C00` | Shutdown: pantalla apagada durante la configuración. |
| P2 | `0x0F00` | Display Test desactivado. |
| P3 | `0x0900` | Decode Mode: control directo de los LED. |
| P4 | `0x0B07` | Scan Limit: 8 filas activas. |
| P5 | `0x0A04` | Intensidad inicial. |
| P6 – P13 | `0x0100` … `0x0800` | Limpian las 8 filas. |
| P14 | `0x0C01` | Shutdown desactivado: pantalla encendida. |

### Datapath

<img src="diagramas/bloques/Datapath.png" width="700" alt="Datapath del TX_SPI y del secuenciador">

**TX_SPI**

| Bloque | Función |
| --- | --- |
| Registro de corrimiento de 64 bits | Con `INIT` carga `DATA_TX`; con `SH` se desplaza una posición a la izquierda. Su bit 63 sale por `SDOUT`. |
| Contador `BIT_CNT` | Se reinicia con `INIT` y aumenta con `INC` cada vez que se envía un bit. |
| Comparador | Activa `Z` cuando `BIT_CNT == 64`. |

**SECUENCIADOR**

| Bloque | Función |
| --- | --- |
| Contador `SEL` | Se reinicia con `Reset` y aumenta con `INC` después de cada comando enviado. |
| Comparador | Activa `Z` cuando `SEL == 14`. |
| MUX 14:1 | Entrega en `DATA_TX[63:0]` el comando `P[SEL]`. |

> Cada bloque tiene su propia señal `Z`: la del TX_SPI viene de `BIT_CNT == 64` y la del SECUENCIADOR de `SEL == 14`.

### Secuenciador

#### Diagrama de flujo

<img src="diagramas/flujo/Flujo%20de%20secuencia.png" width="350" alt="Diagrama de flujo de secuencia">

1. Al iniciar, `SEL = 0` y `START_TX = 0`.
2. Genera un pulso en `START_TX` para que el TX_SPI envíe el comando `P[SEL]`.
3. Espera `DONE_TX = 1`.
4. Incrementa `SEL`.
5. Si `SEL == 14`, termina y activa `DONE_SEQ`; si no, vuelve al paso 2.

#### Diagrama de estados

<img src="diagramas/estados/Secuenciador.png" width="900" alt="Diagrama de estados del secuenciador">

| Estado | Salidas | Transición |
| --- | --- | --- |
| `INI` | `Reset=1`, `INC=0`, `START_TX=0`, `DONE_SEQ=0` | Pasa a `PULSO`. |
| `PULSO` | `Reset=0`, `INC=0`, `START_TX=1`, `DONE_SEQ=0` | Pasa a `ESPERA`. |
| `ESPERA` | `Reset=0`, `INC=0`, `START_TX=0`, `DONE_SEQ=0` | Se queda mientras `DONE_TX=0`; con `DONE_TX=1` pasa a `SEL_INC`. |
| `SEL_INC` | `Reset=0`, `INC=1`, `START_TX=0`, `DONE_SEQ=0` | Pasa a `CHECK`. |
| `CHECK` | `Reset=0`, `INC=0`, `START_TX=0`, `DONE_SEQ=0` | Con `Z=0` vuelve a `PULSO`; con `Z=1` pasa a `FIN`. |
| `FIN` | `Reset=0`, `INC=0`, `START_TX=0`, `DONE_SEQ=1` | Permanece en `FIN`. |


### TX_SPI

#### Diagrama de flujo

<img src="diagramas/flujo/flujo%20de%20transmision.png" width="380" alt="Diagrama de flujo de transmisión">

1. En reposo, `SCLK = 1`, `CS = 1` y `DONE_TX = 0`; se carga la trama en `DATA_TX` y `BIT_CNT = 0`.
2. Espera `START_TX = 1`.
3. Baja `CS`. `SDOUT` muestra siempre el bit 63 de `DATA_TX`.
4. Si `BIT_CNT == 64`, sube `CS` para que los cuatro chips carguen su palabra, activa `DONE_TX` y vuelve al reposo.
5. Si no, con un pulso de `+bit` baja `SCLK`.
6. Con el siguiente `+bit` sube `SCLK` (el MAX7219 lee el bit), desplaza `DATA_TX` e incrementa `BIT_CNT`. Vuelve al paso 4.

#### Diagrama de estados

<img src="diagramas/estados/Transmisor.jpg" width="900" alt="Diagrama de estados del TX_SPI">

| Estado | Salidas | Transición |
| --- | --- | --- |
| `START` | `INIT=1`, `SH=0`, `INC=0`, `SCLK=1`, `CS=1`, `DONE=0` | Se queda mientras `START_TX=0`; con `START_TX=1` pasa a `CHECK`. |
| `CHECK` | `INIT=0`, `SH=0`, `INC=0`, `SCLK=1`, `CS=0`, `DONE=0` | Con `Z=1` pasa a `END1`; con `Z=0` y `+bit=1` pasa a `SCLK0`; si no, se queda. |
| `SCLK0` | `INIT=0`, `SH=0`, `INC=0`, `SCLK=0`, `CS=0`, `DONE=0` | Se queda mientras `+bit=0`; con `+bit=1` pasa a `SHIFT_INC`. |
| `SHIFT_INC` | `INIT=0`, `SH=1`, `INC=1`, `SCLK=1`, `CS=0`, `DONE=0` | Pasa a `CHECK`. |
| `END1` | `INIT=0`, `SH=0`, `INC=0`, `SCLK=1`, `CS=1`, `DONE=1` | Vuelve a `START`. |

### Control MMIO

Máquina de estados de 4 estados dentro de `peripheral_max7219.v`:

| Estado | Función | Transición |
| --- | --- | --- |
| `INIT` | El SECUENCIADOR controla el TX_SPI y envía la inicialización. | Con `DONE_SEQ=1` pasa a `IDLE`. |
| `IDLE` | Espera una orden del procesador. | Si el procesador escribe `1` en `CONTROL`, copia `{DATA_HI, DATA_LO}` en la trama y pasa a `START`. |
| `START` | Envía el pulso `START_TX` al TX_SPI. | Pasa a `WAIT_TX`. |
| `WAIT_TX` | Espera a que el TX_SPI termine. | Con `DONE_TX=1` marca `DONE` y vuelve a `IDLE`. |

`BUSY` (bit 0 de `STATUS`) vale 1 en todos los estados excepto `IDLE`.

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
