# Curiosities

## A starfield made twice

`prepara` (0x59AD) sets up the VDP, the graphics, the eleven tasks and the starfield, and writes 3 in
0xE002 (the 30,000 of the high score)... and has no `ret`: it carries straight on into `campo_estrellas`
(0x59C4), which is the next routine in the ROM. So the random starfield is built twice at power-on, the
second time with the random number where the first one left it. Our copy of the title screen only matches
the cartridge's when it does the same (`formatos.vram_titulo()`).

## Stars that move without moving

The background is a fixed grid of characters 0x20-0x27: each column cycles through four characters, each
row with the phase of the one above (0x59E1), and some gaps are left at random. The characters 0x20-0x23
(one layer) and 0x24-0x27 (the other) are empty except for **one pixel**. Every frame the interrupt erases
that pixel and draws it a little further down in the 32 bytes of the four characters
(`estrella_pinta`, 0x41B3), in the three banks: six writes per layer, and the whole field scrolls. The
second layer moves at half speed, and the speed of the stars changes with the stage and stops while the
beam pulls the ship.

## The formation is painted, not sprites

The forty enemies in formation are characters (see [The enemies](THE-ENEMIES.html)), and the sway of the
formation is done by redrawing their patterns. To place them at any pixel, the graphics script keeps each
formation drawing eight times, shifted one more pixel each time (`orden_12`, 0x9706).

## Sprites that take turns

With more than four sprites on a line, the TMS9918 does not show the fifth. On odd frames the interrupt
sends the sprite table in reverse order (0x4063), so it is a different sprite that disappears each frame:
they flicker instead of vanishing.

## A chip seen twice

The dump is 32 KB, but the cartridge holds 16 KB: two halves of 8 KB, each seen twice (0x4000 = 0x6000 and
0x8000 = 0xA000), because the cartridge does not decode address line A13. The code only uses 0x4000-0x5FFF
and 0x8000-0x9FFF.

## Three letters for GALAGA

The big title is G, A and L: three letters of 4 x 4 characters, built at power-on from 24 bytes; the A is
written three times (see [The texts](THE-TEXTS.html)).

## Stages without bullets

In the stage table, the limit of enemy bullets on screen once the formation is in (0xE095) is 0 in
stages 1 and 10. In the game the pilot played for this site, no enemy bullet appeared in the whole of
stage 1 nor in the challenging stage 3; in stages 2 and 4, yes.

## Endless stages 24 to 27

The stage counter goes back from 27 to 23 (0x5B24): after the 27th stage the game repeats stages 24, 25, 26
and the challenge 27 for ever, with the same table rows.
