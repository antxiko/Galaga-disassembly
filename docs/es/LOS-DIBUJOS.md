# Los dibujos

## La nave y los enemigos

[![](../imagenes/enemigos.png)](../imagenes/enemigos_1x1.png)

Leídos de la ROM (`tools/formatos.py`), con el color que llevan en pantalla. Por filas: la nave del
jugador, la nave capturada, el jefe, el jefe tocado una vez, la mariposa y la abeja. Cada uno en ocho
posturas: el número de dibujo es (tipo - 1) x 32 + postura x 4, y el color de cada tipo sale de la tabla de
0x5A75 (6, 12, 9, 5); la nave del jugador es blanca y el jefe se pone azul (4) al recibir el primer disparo
(`jefe_tocado`, 0x82B2). Pincha para verlo a tamaño real.

## Los enemigos de los desafíos

[![](../imagenes/desafio.png)](../imagenes/desafio_1x1.png)

Los ocho enemigos de las fases de desafío, en el orden de la tabla de 0x95ED, cada uno en sus ocho posturas
y con su color. Comparten los dibujos de sprite 0x80-0x9F: antes de cada desafío, `enemigo_desafio`
(0x95C6) monta el que toca y lo sube, y el enemigo que se parte en tres también toma prestado uno de ellos.

## Todo lo demás

[![](../imagenes/otros.png)](../imagenes/otros_1x1.png)

Los demás dibujos vistos en los sprites mientras el piloto jugaba cinco fases, con el color con que
salieron: los cuatro cuadros de la explosión (0xA0-0xAC), el disparo de la nave (0xB0), la bala enemiga
(0xC0) y el cartel de 400 puntos. La fila de abajo es la tabla de carteles de puntos de 0x8827, cada uno con
su color: 400, 800, 1.600, 1.000, 1.000, 1.500, 2.000 y 3.000; tras una explosión, el cartel del premio sale
60 cuadros (`explosion_fin`, 0x87B0).

## El rayo tractor

[![](../imagenes/rayo.png)](../imagenes/rayo_1x1.png)

El rayo no es un sprite: está hecho de caracteres. Siete filas de seis caracteres seguidos desde el primero
de cada fila en la tabla de 0x88C8, pintadas una fila por paso desde la fila 15 de la pantalla (`rayo`,
0x8845). Leído de la ROM y pintado con los patrones y colores que monta el guion.

## Los caracteres

[![](../imagenes/caracteres.png)](../imagenes/caracteres_1x1.png)

Los tres bancos de 256 caracteres de SCREEN 2, con sus colores: las fuentes, el logotipo de namcot, las
estrellas (0x20-0x27), las naves de reserva, el rayo y las insignias. Los tres bancos no son iguales: cada
tercio de la pantalla tiene su propio juego.

## Un guion monta los gráficos

Nada de esto está guardado tal como se ve. `monta_graficos` (0x959C) lee un guion de 141 órdenes en 0x980C:
copiar tantos bloques de 8 bytes, saltar tantos, o una de 13 órdenes (tabla 0x95FD) que montan un enemigo de
16 x 16 en todas sus posturas a partir de un cuarto (`monta_enemigo`, 0x9633), giran un bloque 90 grados
(`gira_90`, 0x96A4), lo reflejan (`refleja`, 0x96F5), hacen siete copias cada una corrida un píxel
(`orden_12`, 0x9706) o suben 2 KB de RAM a la VRAM. La tabla de colores se escribe a tramos con otro guion,
el de 0x98E6 (`colores`, 0x98AE).

`tools/formatos.py` ejecuta ese guion en Python: los dibujos de sprite y la tabla de colores entera que monta
son **idénticos** a lo que deja en la VRAM el cartucho en marcha, y los ocho enemigos de los desafíos son
idénticos a los que monta `enemigo_desafio` (`tests/test_formatos.py`).
