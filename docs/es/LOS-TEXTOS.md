# Los textos

Cada texto de la ROM es un registro [dirección de VRAM][largo][caracteres] que `texto` (0x8A7E) copia a la
tabla de nombres; vuelve apuntando detrás del texto, así que se pueden encadenar. El juego tiene dos fuentes
de letras y números en los caracteres (ver [Los dibujos](LOS-DIBUJOS.html)), y los huecos entre palabras
muchas veces no son un blanco sino un carácter de estrella (0x20-0x27): sobre fondo negro se ven igual.

## El título (0x891B)

| texto | dónde |
|---|---|
| SCORE, HI-SCORE | fila 1 |
| el GALAGA grande | filas 5 a 8 |
| PUSH SPACE KEY | fila 11 |
| el logotipo de namcot, caracteres 0x28-0x2F | fila 15 |
| (C) 1981 1984 NAMCO LTD. | fila 19 |
| ALL RIGHTS RESERVED | fila 21 |

Las letras grandes no están guardadas como dibujos: `letras_titulo` (0x9790) toma tres grupos de cuatro
caracteres (punteros en 0x97EC) y ensancha cada bit a cuatro píxeles y cada fila a cuatro filas
(`letras_amplia`, 0x97C2), en los caracteres 0xA0-0xCF. Y a GALAGA le bastan tres letras: la G (caracteres
0xA1-0xAF), la A (0xB1-0xBF) y la L (0xC1-0xCF), de 4 x 4 caracteres cada una; la A se escribe tres veces.

## Durante la partida

| texto | cuándo sale |
|---|---|
| GAME START | antes de la primera fase (0x45F8) |
| READY | cuando empieza una nave (0x4605) |
| STAGE, CHALLENGING STAGE | al empezar cada fase (0x816D, 0x8175) |
| FIGHTER CAPTURED | cuando el rayo se lleva la nave (0x54F0) |
| SHIP | junto al número de naves de reserva, desde 7 (0x8189) |
| HIGH SCORE, SCORE | el marcador de la derecha (0x461B); SCORE parpadea cada 16 cuadros |
| NUMBER OF HITS, BONUS, SPECIAL BONUS, PERFECT!, 00 PTS | al final de una fase de desafío |
| GAME OVER | 240 cuadros, al perder la última nave |
| -RESULTS-, SHOTS FIRED, NUMBER OF HITS, HIT-MISS RATIO | los resultados (0x45B3) |
| 100.0 | el porcentaje cuando no se ha fallado ningún disparo (0x45EF) |
| GREAT | nunca: ver [Secretos y fallos](SECRETOS-Y-FALLOS.html) |

## El marcador

`bcd_pinta` (0x8649) escribe las seis cifras de los puntos a partir de tres bytes BCD, con los cuatro
primeros ceros en blanco. El cuarto byte, el de los millones, no se escribe en cifras: de 1 a 6 millones,
una marca (carácter 0x3A) por millón en la fila de debajo. A partir de 7 millones debería escribir GREAT,
pero no lo hace nunca.

Las naves de reserva se dibujan a la derecha (`naves_pinta`, 0x80FA), hasta seis; con siete o más, el
número y SHIP.
