# The texts

Every text in the ROM is a record [VRAM address][length][characters] that `texto` (0x8A7E) copies to
the name table; it returns pointing after the text, so several can be chained. The game has two fonts
of letters and numbers in the character set (see [The sprites](THE-SPRITES.html)), and the gaps between
words are often not a blank but a star character (0x20-0x27): on a black background they look the same.

## The title screen (0x891B)

| text | where |
|---|---|
| SCORE, HI-SCORE | row 1 |
| the big GALAGA | rows 5 to 8 |
| PUSH SPACE KEY | row 11 |
| the namcot logo, characters 0x28-0x2F | row 15 |
| (C) 1981 1984 NAMCO LTD. | row 19 |
| ALL RIGHTS RESERVED | row 21 |

The big letters are not stored as drawings: `letras_titulo` (0x9790) takes three groups of four
characters (pointers at 0x97EC) and widens every bit into four pixels and every row into four rows
(`letras_amplia`, 0x97C2), into characters 0xA0-0xCF. And GALAGA only needs three letters: G (characters
0xA1-0xAF), A (0xB1-0xBF) and L (0xC1-0xCF), each 4 x 4 characters; the A is written three times.

## During the game

| text | where it comes out |
|---|---|
| GAME START | before the first stage (0x45F8) |
| READY | when a ship starts (0x4605) |
| STAGE, CHALLENGING STAGE | at the start of each stage (0x816D, 0x8175) |
| FIGHTER CAPTURED | when the beam takes the ship (0x54F0) |
| SHIP | next to the number of reserve ships, from 7 on (0x8189) |
| HIGH SCORE, SCORE | the scoreboard on the right (0x461B); SCORE blinks every 16 frames |
| NUMBER OF HITS, BONUS, SPECIAL BONUS, PERFECT!, 00 PTS | at the end of a challenging stage |
| GAME OVER | 240 frames, when the last ship is lost |
| -RESULTS-, SHOTS FIRED, NUMBER OF HITS, HIT-MISS RATIO | the results (0x45B3) |
| 100.0 | the ratio when no shot was missed (0x45EF) |
| GREAT | never: see [Secrets and bugs](SECRETS-AND-BUGS.html) |

## The score

`bcd_pinta` (0x8649) writes the score's six digits from three BCD bytes, with the first four zeros
blank. The fourth byte, the millions, is not written as a digit: from 1 to 6 million, one mark (character
0x3A) per million on the row below. From 7 million on it should write GREAT, but it never does.

The reserve ships are drawn on the right (`naves_pinta`, 0x80FA), up to six; with seven or more, the number
and SHIP.
