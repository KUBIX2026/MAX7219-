# Pruebas de integración con KUBIX

Estos bancos de pruebas fueron desarrollados durante
la integración del periférico MAX7219 con el procesador
FemtoRV32 de la consola KUBIX.

## Bancos de pruebas

| Archivo | Descripción | Tramas esperadas |
|---|---|---:|
| bench_max7219_flash.v | Comunicación MMIO desde firmware | 22 |
| bench_max7219_graphics.v | Transmisión de imágenes y eventos | 38 |
| bench_max7219_demo.v | Demostración gráfica completa | 222 |

## Dependencias externas

- Repositorio general KUBIX.
- Implementación compatible del SOC y FemtoRV32.
- Modelo de simulación de la memoria SPI Flash.
- Firmware de prueba compilado para RISC-V.
- Icarus Verilog y herramientas de compilación.

Repositorio de referencia:

https://github.com/KUBIX2026/KUBIX

## Archivo de referencia

max7219_demo_expected.hex contiene 222 tramas:

- 14 tramas de inicialización.
- 208 tramas correspondientes a 26 imágenes.

## Alcance

Estos testbench se conservan como evidencia del
desarrollo de integración y requieren dependencias
externas para su ejecución.

No forman parte de las simulaciones independientes
del periférico ejecutadas mediante el Makefile de rtl.

La validación de la última versión del SOC y las
pruebas físicas conjuntas permanecen pendientes.
