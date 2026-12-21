# Por dentro

## Rehacer la ROM

La imagen del cartucho no se distribuye. Con la tuya en la raíz como `galaga.rom` (32 KB, sha1 faa5aef2...):

    make            # trazado, listado, verify (byte a byte) y las comprobaciones
    make test       # el listado contra la ROM, los formatos contra el cartucho en marcha, y la web

Hacen falta `pasmo`, `z80dasm` y Python 3; para las imágenes y los MP3 (`make imagenes`, `make musica`),
PIL, numpy y lameenc.

| | |
|---|---|
| explicado | 100 % |
| bytes de código | 10.239 |
| bytes de datos | 6.145 |
| rutinas y etiquetas | 666 |
| instrucciones comentadas | 4.508 de 5.800 (77,7 %) |

Las cifras son de los 16 KB del chip; las dos copias de 8 KB que se ven en 0x6000 y 0xA000 están declaradas
como espejo y el reensamblado las vuelve a poner.

## Once tareas en la interrupción

El arranque (`arranque`, 0x4017) borra 0xE000-0xEFFE, abre la segunda mitad del cartucho en la página 2,
prepara el VDP, monta los gráficos, crea las tareas y deja en H.KEYI un salto a `cuadro` (0x404C). La
interrupción no vuelve a donde estaba: pone una pila nueva y hace el cuadro entero, y luego espera al
siguiente (`espera_cuadro`, 0x4044).

En cada cuadro: sube los 32 sprites (0xE780, al revés en los cuadros impares), mueve las dos capas de
estrellas, hace sonar el motor de sonido, lee el joystick y el teclado, mira STOP y da paso a la tarea 0.

Cada tarea tiene un bloque de 32 bytes en 0xE500 con su propia pila dentro (`crea_tareas`, 0x417D).
`pasa_a` (0x4164) cambia de pila y despierta la tarea donde se quedó; `cede` (0x416E) hace lo contrario.
La tarea 0 es la directora: es la que da paso a las demás, cuadro a cuadro, en el orden que necesita cada
parte del juego (`partida_cuadro`, 0x426C).

| tarea | bloque | arranque | qué hace |
|---|---|---|---|
| 0 | 0xE500 | 0x41D7 | el guion del juego: título, fases, resultados |
| 1 | 0xE520 | 0x4635 | la formación, pintada con caracteres |
| 2 | 0xE540 | 0x4D04 | los objetos que vuelan y sus rutas |
| 3 | 0xE560 | 0x8003 | STAGE, CHALLENGING STAGE y las insignias |
| 4 | 0xE580 | 0x875A | el rayo tractor y las explosiones |
| 5 | 0xE5A0 | 0x534E | la nave, según la fase de juego (0xE028) |
| 6 | 0xE5C0 | 0x570B | los disparos de la nave |
| 7 | 0xE5E0 | 0x48E3 | quién baja, y las oleadas de entrada |
| 8 | 0xE600 | 0x8193 | los choques |
| 9 | 0xE620 | 0x5E5E | el ritmo de los ataques |
| 10 | 0xE640 | 0x5848 | las balas enemigas |

La tabla de arranques está en 0x4197, cerrada con 0x0000. Qué rutina despierta cada bloque se ha
comprobado ejecutando el cartucho, y un test comprueba que cada "tarea N" de los comentarios del listado es
el bloque que se pasa (`tests/test_listado.py`).

## Las fases de juego

La tarea 5 hace una de 12 fases de juego (0xE028, tabla 0x5357): 0, 6 y 7 la normal; 1 la nave doble; 2 la
nave atrapada por el rayo subiendo; 3 una nave nueva entrando; 4 y 5 la nave capturada con su jefe; 8 la
nave que vuelve a bajar cuando el jefe del rayo cae a tiempo; 9 la nave explotando; 10 FIGHTER CAPTURED;
11 la nave rescatada ocupando su sitio.

## La RAM

| dirección | qué es |
|---|---|
| 0xE000-0xE0FF | las variables: los puntos en 0xE040-0xE043 (BCD), el récord en 0xE001, la fase de juego (0xE028), la fase (0xE075), el ritmo... |
| 0xE100-0xE115 | las cuatro explosiones de enemigos y los carteles de puntos |
| 0xE116 | la explosión de la nave |
| 0xE120-0xE124 | el rayo tractor |
| 0xE130, 0xE140 | los dos disparos y las ocho balas |
| 0xE180-0xE18F | lo que el motor de sonido manda al PSG |
| 0xE190-0xE2D7 | las 41 voces del motor de sonido |
| 0xE300-0xE3FF | la formación: quién hay en cada una de las 40 casillas y dónde están |
| 0xE400-0xE4CF | los 13 objetos que vuelan, de 16 bytes |
| 0xE500-0xE65F | los bloques de las 11 tareas |
| 0xE780, 0xE700 | la tabla de sprites, y su copia al revés |
| 0xE800 | sitio para montar gráficos (la formación, los enemigos de los desafíos) |
| 0xEF00-0xEFFF | el fondo de estrellas: 8 filas de 32 caracteres |

Un objeto que vuela: +0 tipo (1 nave capturada, 2 jefe, 3 mariposa, 4 abeja, 5 enemigo transformado), +1
contador de pasos, +2/+3 ruta, +4 estado (bit 7 en espejo), +5 dirección (0-31), +6 velocidad, +7/+8
fracciones de y y de x, +9 casilla de la formación, +10 repeticiones, +11 balas que le quedan, +12 escoltas
o color, +13 dirección pedida, +14/+15 vuelta de la orden 0x82.

## Las herramientas

| | |
|---|---|
| `tools/z80trace.py`, `mkasm.py` | traza el flujo desde INIT, la interrupción y las 11 tareas, y escribe el listado con las notas |
| `tools/cartucho_run.py` | el cartucho en marcha: el Z80 en Python con la BIOS, cuadro a cuadro |
| `tools/formatos.py` | el guion de los gráficos, el título, el fondo de estrellas y las fases, leídos de la ROM |
| `tools/sonidos.py` | el motor de sonido en Python, cotejado con el cartucho y convertido en MP3 |
| `tools/piloto.py` | el jugador de las GIF, con rebobinado |
| `tools/imagenes.py` | las imágenes y las GIF |
