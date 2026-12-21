# The game

## The controls

The cursor keys or a joystick in either port move the ship left and right; the space bar, X or the
joystick button fire (`cuadro`, 0x404C, reads them all every frame). The ship moves 1.5 pixels per frame
(1 and 2 alternately) between x = 8 and 0xB7 (`nave_mueve`, 0x536F). A shot leaves when fire is
pressed; holding it down fires again every 20 frames, and there can never be more than two shots on screen
(`disparos`, 0x570B). STOP pauses and resumes the game (0x4141).

## The title screen

[![](imagenes/titulo.png)](imagenes/titulo_1x1.png)

Built from the ROM without running the cartridge (`formatos.vram_titulo()`): the VDP in SCREEN 1, the
big GALAGA letters made from 12 small ones (`letras_titulo`, 0x9790), the starfield, the two scores and
the ten texts of 0x891B. **Checked against the running cartridge**: the name table, the colours, the
registers and the starfield are identical byte for byte; only the two pixels of the moving stars differ,
because they move every frame. Click it for actual size.

The high score at power-on is 30,000 (0x59BF, in `prepara`).

## A game

Played on our emulator, at the MSX's pace (60 frames per second; the GIF keeps one in two): from the
space bar to the end of stage 1. The controls are pressed by `tools/piloto.py`: it stands under the
nearest enemy and fires, and gets out of the way of bullets and divers. If the ship is hit, it goes back
to a snapshot a few seconds earlier and tries something else; the GIF is the path where it is not hit.

![](imagenes/partida.gif)

## The stages

Every stage is a formation of 40 enemies: 4 bosses, 16 butterflies and 20 bees (`formacion_vacia`,
0x5A79). They fly in in five waves of eight and then start diving. Every fourth stage (3, 7, 11...) is a
**challenging stage**: forty enemies that fly past, and the only thing that counts is how many you
hit.

What changes from one stage to the next lives in a table of 20 rows of 6 bytes at 0x5C0D (`fase_nueva`,
0x5AF7), one row per normal stage, read as nibbles:

- which of the three sets of entry waves is used, whether the paths speed up, and how many extra enemies
  join the waves;
- how often bees, butterflies and bosses dive, and how many bullets each one may fire;
- how many bullets can be on screen at once, and whether an enemy may turn into three (from stage 4);
- the speed of the stars and the bonus for the enemies that split.

After stage 27 the counter goes back to stage 24 (0x5B24): stages 24 to 27, three normal ones and a
challenge, repeat for ever.

## The challenging stage

![](imagenes/desafio.gif)

The first challenging stage, stage 3, played by the same pilot. Eight challenges are different (0x5CCF):
each brings its own enemy (`enemigo_desafio`, 0x95C6) and its own paths. The last enemy of each wave of
eight gives a prize: 1,000 points in the first two challenges, 1,500 in the next two, then 2,000 and
3,000 (0x5CC0). At the end comes NUMBER OF HITS and a bonus of 100 points per hit; with all 40,
SPECIAL BONUS 10000 PTS and PERFECT! blinking (`bonus_premio`, 0x44B9).

## The score

The table at 0x85C7 has 15 prizes:

| | in the formation | diving |
|---|---|---|
| bee | 50 | 100 |
| butterfly | 80 | 160 |
| boss | 150 | 400, 800 or 1,600 (alone, with one or with two escorts) |

Shooting down your own captured ship costs it and gives 500 or 1,000 points.

The extra ships come at 30,000 and 70,000 points, and then every 70,000 (140,000, 210,000...): `marcador`
(0x85E5) compares the ten-thousands of the score with the next goal and adds 7 to it in BCD.

The stage number is shown with insignias at the bottom right: it is broken down into 50, 30, 20, 10, 5
and 1 (0x8155), one insignia every 8 frames with its sound (`insignias`, 0x806F).

## The results

When the last ship is lost: GAME OVER and the results (`vida_perdida`, 0x430C): SHOTS FIRED, NUMBER OF
HITS and HIT-MISS RATIO with one decimal, worked out by repeated subtraction in BCD (`porcentaje`,
0x8B59). If not a single shot was missed, the game does not divide: it writes 100.0 straight away
(`porcentaje_lleno`, 0x43EA).
