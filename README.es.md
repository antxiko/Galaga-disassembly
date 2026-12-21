# Galaga - desensamblado comentado

*(Also [in English](README.md).)*

El desensamblado comentado de **Galaga** (Namcot, 1984) para MSX: un chip de 16 KB volcado en 32 KB, en el que cada mitad de 8 KB se ve dos veces.

- **100 %** del binario explicado: 10.239 bytes de código y 6.145 de datos con nombre; ni un byte sin asignar.
- **77,7 %** de las instrucciones comentadas, 666 rutinas y etiquetas.
- El listado vuelve a dar el volcado **byte a byte** (`make verify`).
- Todas las imágenes y los sonidos salen de leer la ROM o de ejecutarla en un Z80 escrito en Python (`make imagenes`, `make musica`); el guion de los gráficos, el título y los veinte sonidos leídos de la ROM están cotejados con el cartucho en marcha.
- Once tareas que se ceden el turno corren dentro de la interrupción del VDP; el GREAT del marcador a los 7 millones de puntos se escribe en la tabla de colores y no sale nunca, medido en [SECRETOS Y FALLOS](docs/es/SECRETOS-Y-FALLOS.md).

La web: <https://antxiko.github.io/Galaga-disassembly/es/>
(en inglés: <https://antxiko.github.io/Galaga-disassembly/>).

## Rehacerlo

La imagen de la ROM no se distribuye. Pon la tuya en la raíz como `galaga.rom` (sha1 `faa5aef2...`) y ejecuta `make`. El detalle, en [POR DENTRO](docs/es/POR-DENTRO.md).

## Legal

El juego es de Namco (Bandai Namco) y de sus titulares. La licencia de `LICENSE` cubre solo las herramientas, los comentarios, el análisis y la documentación de aquí. Mira [AVISO-LEGAL.md](AVISO-LEGAL.md).
