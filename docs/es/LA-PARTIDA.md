# La partida

## Los mandos

Los cursores o un joystick en cualquiera de los dos puertos mueven la nave a izquierda y derecha; la barra,
la X o el botón del joystick disparan (`cuadro`, 0x404C, lo lee todo en cada cuadro). La nave se mueve a
1,5 píxeles por cuadro (1 y 2 alternos) entre x = 8 y 0xB7 (`nave_mueve`, 0x536F). El disparo sale al
pulsar; manteniendo el botón vuelve a salir cada 20 cuadros, y nunca hay más de dos disparos en pantalla
(`disparos`, 0x570B). STOP para y reanuda la partida (0x4141).

## El título

[![](../imagenes/titulo.png)](../imagenes/titulo_1x1.png)

Montado desde la ROM sin ejecutar el cartucho (`formatos.vram_titulo()`): el VDP en SCREEN 1, las letras
grandes de GALAGA hechas con 12 pequeñas (`letras_titulo`, 0x9790), el fondo de estrellas, los dos
marcadores y los diez textos de 0x891B. **Cotejado con el cartucho en marcha**: la tabla de nombres, los
colores, los registros y el fondo de estrellas son idénticos byte a byte; solo cambian los dos píxeles de
las estrellas que se mueven, porque se mueven en cada cuadro. Pincha para verlo a tamaño real.

El récord al encender es 30.000 (0x59BF, en `prepara`).

## Una partida

Jugada en nuestro emulador, al ritmo del MSX (60 cuadros por segundo; la GIF guarda uno de cada dos): de la
barra al final de la fase 1. Los mandos los pulsa `tools/piloto.py`: se pone debajo del enemigo más cercano
y dispara, y se aparta de las balas y de los que bajan. Si le dan, vuelve a una foto de unos segundos antes
y prueba otra cosa; la GIF es el camino en el que no le dan.

![](../imagenes/partida.gif)

## Las fases

Cada fase es una formación de 40 enemigos: 4 jefes, 16 mariposas y 20 abejas (`formacion_vacia`, 0x5A79).
Entran en cinco oleadas de ocho y después empiezan a bajar. Cada cuarta fase (la 3, la 7, la 11...) es una
**fase de desafío**: cuarenta enemigos que pasan de largo, y solo cuenta a cuántos les das.

Lo que cambia de una fase a otra está en una tabla de 20 filas de 6 bytes en 0x5C0D (`fase_nueva`,
0x5AF7), una fila por fase normal, leída en nibbles:

- cuál de los tres juegos de oleadas de entrada se usa, si las rutas aceleran y cuántos enemigos de más
  entran con las oleadas;
- cada cuánto bajan abejas, mariposas y jefes, y cuántas balas puede disparar cada uno;
- cuántas balas puede haber a la vez en pantalla, y si un enemigo puede convertirse en tres (desde la fase 4);
- la velocidad de las estrellas y el premio por los enemigos que se desdoblan.

Pasada la fase 27, el contador vuelve a la 24 (0x5B24): las fases 24 a 27, tres normales y un desafío, se
repiten para siempre.

## La fase de desafío

![](../imagenes/desafio.gif)

La primera fase de desafío, la 3, jugada por el mismo piloto. Hay ocho desafíos distintos (0x5CCF): cada
uno trae su enemigo (`enemigo_desafio`, 0x95C6) y sus rutas. El último enemigo de cada oleada de ocho da
un premio: 1.000 puntos en los dos primeros desafíos, 1.500 en los dos siguientes, luego 2.000 y 3.000
(0x5CC0). Al final sale NUMBER OF HITS y un bonus de 100 puntos por acierto; con los 40, SPECIAL BONUS
10000 PTS y PERFECT! parpadeando (`bonus_premio`, 0x44B9).

## Los puntos

La tabla de 0x85C7 tiene 15 premios:

| | en la formación | bajando |
|---|---|---|
| abeja | 50 | 100 |
| mariposa | 80 | 160 |
| jefe | 150 | 400, 800 o 1.600 (solo, con una escolta o con dos) |

Derribar tu propia nave capturada te la quita y da 500 o 1.000 puntos.

Las naves de más llegan a los 30.000 y a los 70.000 puntos, y después cada 70.000 (140.000, 210.000...):
`marcador` (0x85E5) compara las decenas de millar de los puntos con la siguiente meta y le suma 7 en BCD.

El número de la fase sale con insignias abajo a la derecha: se descompone en 50, 30, 20, 10, 5 y 1
(0x8155), una insignia cada 8 cuadros con su sonido (`insignias`, 0x806F).

## Los resultados

Al perder la última nave: GAME OVER y los resultados (`vida_perdida`, 0x430C): SHOTS FIRED, NUMBER OF
HITS y HIT-MISS RATIO con un decimal, calculado a base de restas en BCD (`porcentaje`, 0x8B59). Si no se ha
fallado ni un disparo, el juego no divide: escribe 100.0 directamente (`porcentaje_lleno`, 0x43EA).
