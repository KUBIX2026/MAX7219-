# Interfaz MMIO del MAX7219

Dirección base: 0x004A0000.

## Registros

| Registro | Offset | Acceso |
|---|---|---|
| DATA_LO | 0x00 | Escritura |
| DATA_HI | 0x04 | Escritura |
| CONTROL | 0x08 | Escritura |
| STATUS | 0x0C | Lectura |

## Registro STATUS

| Bit | Nombre | Descripción |
|---|---|---|
| 0 | BUSY | Periférico ocupado |
| 1 | INIT_DONE | Inicialización completada |
| 2 | DONE | Transmisión completada |

## Secuencia de transmisión

1. Esperar la finalización de la inicialización.
2. Comprobar que BUSY sea cero.
3. Escribir los 32 bits inferiores en DATA_LO.
4. Escribir los 32 bits superiores en DATA_HI.
5. Escribir 1 en CONTROL.
6. El periférico transmite los 64 bits mediante SPI.
7. Consultar STATUS para verificar la finalización.

Cada trama contiene cuatro palabras de 16 bits,
una para cada controlador MAX7219 de la cadena.

Una imagen completa requiere ocho tramas de 64 bits.
