# Los enemigos

## La formación no son sprites

El MSX puede enseñar 32 sprites, y solo cuatro en la misma línea. Cuarenta enemigos en formación no caben,
así que la formación se **pinta con caracteres** (`formacion`, 0x4635): cada enemigo son 2 x 2 caracteres
cuyos patrones se rehacen en la RAM (0xE800) y se suben, 8 trozos por paso (`formacion_sube`, 0x4841). La
formación se mece de lado a lado píxel a píxel; para poder pintar un enemigo en cualquier píxel, el guion de
los gráficos guarda cada dibujo de la formación siete veces más, cada una corrida un píxel a la derecha
(`orden_12`, 0x9706). Solo lo que sale de la formación es un sprite: doce objetos voladores de 16 bytes en
0xE400 (trece cuando vuela la nave capturada: es el objeto 0xE4C0), cada uno con su sprite en 0xE780
(`vuelo`, 0x4D04).

## Quién baja y cuándo

`ataques` (0x48E3) manda enemigos abajo: cada tantos cuadros un jefe con hasta dos escoltas
(`ataque_jefe`, 0x4948) y, en cuadros alternos, una mariposa o una abeja (`ataque_mariposa_abeja`,
0x4A01), mientras haya menos de un número dado en el aire. Cada cuánto y cuántos depende de la tabla de
fases y del tiempo: `ritmo` (0x5E5E) cuenta los segundos de la fase y, según lo que dura y los enemigos
que quedan, toma los valores de las tablas de 0x5F0F (abejas), 0x5F2D (mariposas), 0x5F4B (cuántos vuelan
a la vez, de 2 a 7), 0x5F73 (balas por enemigo, de 1 a 4) y 0x5F93 (jefes). Cuando quedan pocos, atacan
todos: siete en el aire a la vez.

## Las rutas de vuelo son pequeños programas

Cada vuelo, entrada o bajada es una **ruta**: una tira de bytes que se lee de uno en uno (`ruta_paso`,
0x4D5B). Un byte por debajo de 0x80 dice cuántos pasos volar y si recto o girando a un lado o al otro; un
byte de 0x80 a 0x8F es una orden (`ruta_orden`, 0x4DC8; tabla en 0x4DA8):

| orden | qué hace |
|---|---|
| 0x80, 0x81 | más deprisa, más despacio |
| 0x82, 0x83 | llamar a otro trozo de ruta y volver |
| 0x84 | cambiar de estado |
| 0x85, 0x89 | apuntar a una dirección, poco a poco o de golpe |
| 0x86, 0x87 | poner el sprite en una x o una y |
| 0x88 | fijar la velocidad |
| 0x8A | más deprisa, si la fase lo dice |
| 0x8B | volver arriba y apuntar a su casilla de la formación (o a la nave) |
| 0x8C | bajar de largo, si la nave no está |
| 0x8D | velocidad 2, si la fase lo dice |
| 0x8E | pararse y abrir el rayo tractor (los jefes) |
| 0x8F | solo los jefes siguen |

Con el bit 6, el byte siguiente se repite N veces. Una ruta puede ir en espejo: la misma ruta vuela a la
izquierda o a la derecha. Hay 32 direcciones; cada paso suma a una fracción el paso en y y en x de la tabla
de 0x9FA0 (velocidad x 32 + dirección) y mueve el sprite la parte entera (`volando`, 0x4F34).

Cada objeto pasa por 17 estados (tabla 0x4F12): volando, girando (`gira_hacia`, 0x4FD9, siempre por el
lado más corto), volviendo a su casilla (`a_su_casilla`, 0x503F), posándose (`se_posa`, 0x50C1),
esperando al rayo, la transformación...

## Las balas

Cada dos cuadros, uno de los enemigos que vuelan, por turno, puede disparar a la nave (`balas`, 0x5848),
si le quedan balas (de 1 a 4, según la fase) y las balas en pantalla no pasan del tope de la fase. La
dirección es la de la nave (`direccion_a_la_nave`, 0x598A), pero limitada a las direcciones 0x0D-0x12:
una bala siempre va hacia abajo.

## El rayo tractor

Un jefe que baja puede pararse y abrir el rayo (orden 0x8E, 0x4ECF). El rayo (`rayo`, 0x8845) se abre una
fila por paso con los seis caracteres de cada fila (0x88C8), queda abierto 120 cuadros y se cierra. Si la
nave está debajo, la atrapa: las estrellas se paran, la nave sube girando hacia el rayo
(`nave_atrapada_sube`, 0x5436), se convierte en una nave roja pegada al jefe y sale FIGHTER CAPTURED
(`nave_capturada`, 0x5480). El jefe vuelve con ella a la formación (`capturada_sube`, 0x5634).

Si derribas a ese jefe cuando baja, la nave capturada baja a unirse a la tuya (`nave_capturada_baja`,
0x510D): dos naves juntas (`nave_doble_mueve`, 0x53AE) cuyo disparo es un solo sprite ancho
(`disparo_doble`, 0x57AA) que acierta en 15 píxeles en vez de 7. Si le das a la nave capturada, la pierdes.

## El enemigo que se parte en tres

Desde la fase 4, si la tabla de fases lo dice y quedan entre 5 y 10 enemigos, uno de las filas de abajo
sale de la formación con su propio sonido, se para en su sitio (`transforma_para`, 0x51CE), parpadea 60
cuadros entre su color y el del enemigo nuevo (`transforma_parpadea`, 0x51FD) y **se convierte en tres**:
se crean dos objetos más con sus propias rutas (0x5BE5). Cada uno vale 160 puntos, y el último que cae trae
el premio de la tabla de fases (0xE0AA, 0x8287): 1.000 puntos en las fases 4-6 y 16-18, 2.000 en las 8-10
y 20-22, 3.000 en las 12-14 y 24-26.

![](../imagenes/transforma.gif)

La fase 4 de la misma partida jugada por el piloto. El enemigo nuevo se dibuja con los gráficos de uno de
los enemigos de los desafíos, cargados al empezar la fase (0x5BDB).

## Las fases de desafío

Cuarenta enemigos entran en cinco oleadas de ocho con sus propias rutas (0x5D0B); en la partida jugada para
esta web, ninguno disparó ni una bala. Los ocho desafíos usan ocho enemigos distintos (0x5CCF): antes de
cada uno, `enemigo_desafio` (0x95C6) monta sus ocho posturas y las sube a los dibujos de sprite 0x80-0x9F,
con su color.

![](../imagenes/desafio.png)

## Los choques

`choques` (0x8193): un disparo da a un enemigo que vuela si está a menos de 6 píxeles en y y de 7 en x
(`disparo_da`, 0x81E4); contra la formación, que no son sprites, busca la fila por su y y después la
casilla por su x (`disparo_formacion`, 0x83AC). Un jefe aguanta dos disparos: el primero lo pone azul
(`jefe_tocado`, 0x82B2). La nave choca con un enemigo si |dy| + |dx| < 14 y con una bala si está a menos
de 8 (`nave_choca`, 0x84E2).
