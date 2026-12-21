# The enemies

## The formation is not made of sprites

The MSX can show 32 sprites, and only four on the same line. Forty enemies in formation would not fit,
so the formation is **painted with characters** (`formacion`, 0x4635): each enemy is 2 x 2 characters
whose patterns are rebuilt in RAM (0xE800) and uploaded, 8 chunks per step (`formacion_sube`, 0x4841).
The formation sways from side to side a pixel at a time; to draw an enemy at any pixel, the graphics
script stores each formation drawing seven more times, each shifted one pixel to the right
(`orden_12`, 0x9706). Only what leaves the formation becomes a sprite: twelve flying objects of 16 bytes
at 0xE400 (thirteen when the captured ship is flying: it is object 0xE4C0), each with its sprite at
0xE780 (`vuelo`, 0x4D04).

## Who dives and when

`ataques` (0x48E3) sends enemies down: every so many frames a boss with up to two escorts
(`ataque_jefe`, 0x4948), and, on alternate frames, a butterfly or a bee (`ataque_mariposa_abeja`,
0x4A01), as long as there are fewer than a set number already in the air. How often and how many
depend on the stage table and on the time: `ritmo` (0x5E5E) counts the seconds of the stage and, from
how long it has lasted and how many enemies are left, picks the values from the tables at 0x5F0F
(bees), 0x5F2D (butterflies), 0x5F4B (how many fly at once, 2 to 7), 0x5F73 (bullets per enemy, 1 to
4) and 0x5F93 (bosses). When few are left, they all attack: seven in the air at once.

## The flight paths are little programs

Every flight, entry or dive is a **path**: a string of bytes read one at a time (`ruta_paso`,
0x4D5B). A byte below 0x80 says how many steps to fly and whether to fly straight or turn to one side or
the other; a byte from 0x80 to 0x8F is an order (`ruta_orden`, 0x4DC8; table at 0x4DA8):

| order | what it does |
|---|---|
| 0x80, 0x81 | faster, slower |
| 0x82, 0x83 | call another piece of path and come back |
| 0x84 | change state |
| 0x85, 0x89 | aim at a direction, gradually or at once |
| 0x86, 0x87 | put the sprite at an x or a y |
| 0x88 | set the speed |
| 0x8A | faster, if the stage says so |
| 0x8B | go back up and aim at its place in the formation (or at the ship) |
| 0x8C | dive straight down, if the ship is not there |
| 0x8D | speed 2, if the stage says so |
| 0x8E | stop and open the tractor beam (bosses) |
| 0x8F | only bosses carry on |

With bit 6 the next byte is repeated N times. A path can be mirrored: the same path flies left or
right. There are 32 directions; each step adds to a fraction the y and x step of the table at 0x9FA0
(speed x 32 + direction) and moves the sprite by the whole part (`volando`, 0x4F34).

Each object goes through 17 states (table 0x4F12): flying, turning (`gira_hacia`, 0x4FD9, always by
the shortest side), going back to its place (`a_su_casilla`, 0x503F), landing (`se_posa`, 0x50C1),
waiting for the beam, the transformation...

## Bullets

Every two frames, one of the enemies in the air, in turn, may fire at the ship (`balas`, 0x5848), as
long as it has bullets left (1 to 4, depending on the stage) and the bullets on screen do not exceed the
limit of the stage. The direction is that of the ship (`direccion_a_la_nave`, 0x598A), but limited to
directions 0x0D-0x12: a bullet always goes downwards.

## The tractor beam

A diving boss can stop and open the beam (order 0x8E, 0x4ECF). The beam (`rayo`, 0x8845) opens a row
per step with the six characters of each row (0x88C8), stays open 120 frames and closes. If the ship is
under it, it is caught: the stars stop, the ship rises turning towards the beam (`nave_atrapada_sube`,
0x5436), becomes a red ship stuck on the boss and FIGHTER CAPTURED appears (`nave_capturada`,
0x5480). The boss goes back to the formation with it (`capturada_sube`, 0x5634).

Shoot that boss while it dives and the captured ship comes down to join yours (`nave_capturada_baja`,
0x510D): two ships side by side (`nave_doble_mueve`, 0x53AE) whose shot is a single wide sprite
(`disparo_doble`, 0x57AA) that hits over 15 pixels instead of 7. Shooting the captured ship itself loses it.

## The enemy that splits in three

From stage 4, if the stage table says so and there are between 5 and 10 enemies left, an enemy from the
bottom rows leaves the formation with its own sound, stops in its place (`transforma_para`, 0x51CE),
blinks for 60 frames between its colour and that of the new enemy (`transforma_parpadea`, 0x51FD) and
**turns into three**: two more objects are created with their own paths (0x5BE5). Each one is worth 160
points, and the one that falls last brings the prize of the stage table (0xE0AA, 0x8287): 1,000 points
in stages 4-6 and 16-18, 2,000 in 8-10 and 20-22, 3,000 in 12-14 and 24-26.

![](imagenes/transforma.gif)

Stage 4 of the same game played by the pilot. The new enemy is drawn with the graphics of one of the
challenge enemies, loaded at the start of the stage (0x5BDB).

## The challenging stages

Forty enemies come in five waves of eight with their own paths (0x5D0B); in the game played for this
site, none of them fired a single bullet. The eight
challenges use eight different enemies (0x5CCF): before each one, `enemigo_desafio` (0x95C6) builds its
eight postures and uploads them to the sprite patterns 0x80-0x9F, with its colour.

![](imagenes/desafio.png)

## Collisions

`choques` (0x8193): a shot hits a flying enemy if it is less than 6 pixels away in y and 7 in x
(`disparo_da`, 0x81E4); against the formation, which is not made of sprites, it looks for the row by
its y and then the place by its x (`disparo_formacion`, 0x83AC). A boss takes two shots: the first
turns it blue (`jefe_tocado`, 0x82B2). The ship collides with an enemy if |dy| + |dx| < 14 and with a
bullet if it is closer than 8 (`nave_choca`, 0x84E2).
