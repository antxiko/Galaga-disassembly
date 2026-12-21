# The sprites

## The ship and the enemies

[![](imagenes/enemigos.png)](imagenes/enemigos_1x1.png)

Read from the ROM (`tools/formatos.py`), with the colour each one is given on screen. By rows: the
player's ship, the captured ship, the boss, the boss after the first hit, the butterfly and the bee.
Each in eight postures: the drawing number is (type - 1) x 32 + posture x 4, and the colour of each type
comes from the table at 0x5A75 (6, 12, 9, 5); the player's ship is white and the boss turns blue (4) when
it is hit (`jefe_tocado`, 0x82B2). Click it for actual size.

## The challenge enemies

[![](imagenes/desafio.png)](imagenes/desafio_1x1.png)

The eight enemies of the challenging stages, in the order of table 0x95ED, each in its eight postures and
with its colour. They share the sprite patterns 0x80-0x9F: before each challenge, `enemigo_desafio`
(0x95C6) builds the one that is due and uploads it, and the enemy that splits in three borrows one of
them too.

## Everything else

[![](imagenes/otros.png)](imagenes/otros_1x1.png)

The other drawings seen in the sprites while the pilot played five stages, with the colour they were
shown in: the four frames of the explosion (0xA0-0xAC), the ship's shot (0xB0), the enemy bullet (0xC0)
and the 400-point sign. The bottom row is the table of point signs at 0x8827, each with its colour: 400,
800, 1,600, 1,000, 1,000, 1,500, 2,000 and 3,000; after an explosion, the sign of the prize appears for
60 frames (`explosion_fin`, 0x87B0).

## The tractor beam

[![](imagenes/rayo.png)](imagenes/rayo_1x1.png)

The beam is not a sprite: it is made of characters. Seven rows of six consecutive characters from the
first of each row in the table at 0x88C8, painted one row per step from row 15 of the screen
(`rayo`, 0x8845). Read from the ROM and painted with the patterns and colours the script builds.

## The characters

[![](imagenes/caracteres.png)](imagenes/caracteres_1x1.png)

The three banks of 256 characters of SCREEN 2, with their colours: the fonts, the namcot logo, the stars
(0x20-0x27), the reserve ships, the beam and the insignias. The three banks are not the same: each third of the screen gets its own set.

## A script builds the graphics

None of this is stored as it is shown. `monta_graficos` (0x959C) reads a script of 141 orders at 0x980C:
copy so many 8-byte blocks, skip so many, or one of 13 orders (table 0x95FD) that build a 16 x 16 enemy in
all its postures from a quarter (`monta_enemigo`, 0x9633), turn a block 90 degrees (`gira_90`, 0x96A4),
mirror it (`refleja`, 0x96F5), make seven copies each shifted one pixel (`orden_12`, 0x9706) or upload
2 KB of RAM to the VRAM. The colour table is written in runs from another script at 0x98E6 (`colores`,
0x98AE).

`tools/formatos.py` runs that script in Python: the sprite patterns and the whole colour table it builds
are **identical** to what the running cartridge leaves in the VRAM, and the eight challenge enemies are
identical to those `enemigo_desafio` builds (`tests/test_formatos.py`).
