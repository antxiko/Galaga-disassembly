# Curiosidades

## Un fondo de estrellas hecho dos veces

`prepara` (0x59AD) pone el VDP, los gráficos, las once tareas y el fondo de estrellas, y escribe un 3 en
0xE002 (los 30.000 del récord)... y no tiene `ret`: sigue de largo en `campo_estrellas` (0x59C4), que es la
rutina siguiente en la ROM. Así que el fondo de estrellas al azar se hace dos veces al encender, la segunda
con el número al azar donde lo dejó la primera. Nuestra copia del título solo coincide con la del cartucho
cuando hace lo mismo (`formatos.vram_titulo()`).

## Estrellas que se mueven sin moverse

El fondo es una rejilla fija de caracteres 0x20-0x27: cada columna va pasando por cuatro caracteres, cada
fila con la fase de la de arriba (0x59E1), y quedan huecos al azar. Los caracteres 0x20-0x23 (una capa) y
0x24-0x27 (la otra) están vacíos salvo **un píxel**. En cada cuadro la interrupción borra ese píxel y lo
pinta un poco más abajo en los 32 bytes de los cuatro caracteres (`estrella_pinta`, 0x41B3), en los tres
bancos: seis escrituras por capa, y todo el fondo se desplaza. La segunda capa va a la mitad de velocidad, y
la velocidad de las estrellas cambia con la fase y se para mientras el rayo se lleva la nave.

## La formación está pintada, no son sprites

Los cuarenta enemigos en formación son caracteres (ver [Los enemigos](LOS-ENEMIGOS.html)), y el vaivén de la
formación se hace repintando sus patrones. Para ponerlos en cualquier píxel, el guion de los gráficos guarda
cada dibujo de la formación ocho veces, cada una corrida un píxel más (`orden_12`, 0x9706).

## Sprites que se turnan

Con más de cuatro sprites en una línea, el TMS9918 no enseña el quinto. En los cuadros impares la
interrupción manda la tabla de sprites al revés (0x4063), así que cada cuadro desaparece uno distinto:
parpadean en vez de desaparecer.

## Un chip que se ve dos veces

El volcado tiene 32 KB, pero el cartucho lleva 16 KB: dos mitades de 8 KB, cada una vista dos veces
(0x4000 = 0x6000 y 0x8000 = 0xA000), porque el cartucho no decodifica la línea de dirección A13. El código
solo usa 0x4000-0x5FFF y 0x8000-0x9FFF.

## Tres letras para GALAGA

El título grande son la G, la A y la L: tres letras de 4 x 4 caracteres, montadas al encender a partir de 24
bytes; la A se escribe tres veces (ver [Los textos](LOS-TEXTOS.html)).

## Fases sin balas

En la tabla de fases, el tope de balas enemigas en pantalla una vez entrada la formación (0xE095) es 0 en
las fases 1 y 10. En la partida que jugó el piloto para esta web no salió ni una bala enemiga en toda la
fase 1 ni en el desafío de la fase 3; en las fases 2 y 4, sí.

## Las fases 24 a 27, sin fin

El contador de fases vuelve de 27 a 23 (0x5B24): pasada la fase 27, el juego repite las fases 24, 25, 26 y
el desafío 27 para siempre, con las mismas filas de la tabla.
