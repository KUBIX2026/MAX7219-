# Validación de la biblioteca C del MAX7219

Estas pruebas verifican la biblioteca definitiva mediante
registros MMIO simulados, sin necesidad de una FPGA física.

## Requisitos

- GCC.
- Python 3.
- Pillow (python3-pil en Ubuntu).

## Prueba de comportamiento

Desde la raíz del repositorio:

```bash
mkdir -p rtl/build/demo

gcc -std=c99 -O2 -Wall -Wextra -I firmware \
simulaciones/demo/test_max7219_behavior.c \
-o rtl/build/demo/test_max7219_behavior

./rtl/build/demo/test_max7219_behavior
```

Resultado obtenido: 9/9 PASS, 82 transmisiones de filas.

## Demostración gráfica

```bash
gcc -std=c99 -O2 -Wall -Wextra -I firmware \
simulaciones/demo/test_max7219_demo.c \
-o rtl/build/demo/test_max7219_demo

./rtl/build/demo/test_max7219_demo \
> simulaciones/demo/max7219_demo_received.txt

diff -u simulaciones/demo/max7219_demo_expected.hex \
simulaciones/demo/max7219_demo_received.txt
```

Resultado obtenido: 208/208 tramas coincidentes,
correspondientes a 26 imágenes de ocho filas.

## Generación del catálogo

```bash
/usr/bin/python3 simulaciones/demo/visualizar_max7219_demo.py
```

Se utiliza el Python de Ubuntu cuando el entorno
OSS CAD Suite no dispone de Pillow.

## Resultados

- [Prueba de comportamiento](resultados_behavior.txt)
- [Tramas esperadas](max7219_demo_expected.hex)
- [Tramas recibidas](max7219_demo_received.txt)
- [Catálogo esperado](max7219_demo_catalogo_esperado.txt)

![Catálogo gráfico](max7219_demo_catalogo_recibido.png)

## Alcance

La prueba valida la generación de imágenes y las
operaciones MMIO de la biblioteca C mediante un modelo
de software. No sustituye la validación física ni
la simulación completa del procesador FemtoRV32.
