# Secrets and bugs

## BY FUKASHI

At 0x9F96 the ROM says, in ASCII, **BY FUKASHI**: the programmer's signature. It is hidden inside the
table of flight steps (0x9F80 + speed x 32 + direction): it sits in the row of speed 0, which is never
read, because `volando` (0x4F34) checks the speed first and, if it is 0, does not move the object
(0x4F3C). That row holds 22 bytes that look like a drawing and then the ten letters. The tests check
both things: the bytes of the signature and the jump at 0x4F3C (`tests/test_listado.py`).

## A GREAT nobody sees

The score is written with six digits; the millions are drawn as marks below it, one per million. From
7 million points on, `bcd_pinta` (0x8649) should write " GREAT" instead (0x8675). It adds 0x181A to HL
to find the place (0x8667), but by then HL is already a screen address (0x185F or 0x18BF, after the six
digits): the six letters go to 0x3079 and 0x30D9, in the **colour table**. GREAT never appears, and two
characters of the bottom third get the wrong colours.

Checked by running it: with the score set to 7,000,000 in the middle of a game, the VRAM writes go to
0x3079-0x307E and 0x30D9-0x30DE, and the scoreboard only shows 00 (the leading zeros of the six digits are
blank).

## Code that nobody names

At 0x4F06, between the path orders and the table of states, there are 12 bytes that are perfectly good
code: `ld a,(0xE018) / and a / jp nz,0x4DEF / inc de / inc de / jp 0x4DE2` (skip a piece of path while
the ship is reappearing). No jump, no call and no table points at them. The listing keeps it as data,
with the instructions in the comment.

## The CTRL key

The interrupt reads row 7 of the keyboard (STOP, ESC, TAB, RET...) with a mask that depends on CTRL
(0x4122): with CTRL held down all eight keys count; without it, only ESC, TAB, STOP and RET. But of all of
them the game only looks at STOP, for the pause, which is in both masks.
