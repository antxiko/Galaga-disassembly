# Under the hood

## Rebuilding the ROM

The cartridge image is not distributed. With yours in the root as `galaga.rom` (32 KB, sha1 faa5aef2...):

    make            # trace, listing, verify (byte for byte) and the checks
    make test       # the listing against the ROM, the formats against the running cartridge, and the web

You need `pasmo`, `z80dasm` and Python 3; for the pictures and the MP3s (`make imagenes`, `make musica`),
PIL, numpy and lameenc.

| | |
|---|---|
| explained | 100% |
| bytes of code | 10,239 |
| bytes of data | 6,145 |
| routines and labels | 666 |
| instructions commented | 4,508 of 5,800 (77.7%) |

The figures are for the chip's 16 KB; the two 8 KB copies seen at 0x6000 and 0xA000 are declared as a
mirror and the reassembly puts them back.

## Eleven tasks in the interrupt

The start-up code (`arranque`, 0x4017) clears 0xE000-0xEFFE, maps the second half of the cartridge into
page 2, sets up the VDP, builds the graphics, creates the tasks and leaves a jump to `cuadro` (0x404C) in
H.KEYI. The interrupt does not return to where it was: it sets a new stack and runs the whole frame,
and then waits for the next one (`espera_cuadro`, 0x4044).

Every frame: it uploads the 32 sprites (0xE780, backwards on odd frames), moves the two layers of stars,
runs the sound engine, reads the joystick and the keyboard, checks STOP and gives a turn to task 0.

Each task has a 32-byte block at 0xE500 with its own stack inside (`crea_tareas`, 0x417D). `pasa_a`
(0x4164) swaps stacks and wakes the task where it stopped; `cede` (0x416E) does the opposite. Task 0 is
the director: it is the one that gives a turn to the others, frame by frame, in the order each part of
the game needs (`partida_cuadro`, 0x426C).

| task | block | start | what it does |
|---|---|---|---|
| 0 | 0xE500 | 0x41D7 | the script of the game: title, stages, results |
| 1 | 0xE520 | 0x4635 | the formation, painted with characters |
| 2 | 0xE540 | 0x4D04 | the flying objects and their paths |
| 3 | 0xE560 | 0x8003 | STAGE, CHALLENGING STAGE and the insignias |
| 4 | 0xE580 | 0x875A | the tractor beam and the explosions |
| 5 | 0xE5A0 | 0x534E | the ship, according to the phase of play (0xE028) |
| 6 | 0xE5C0 | 0x570B | the ship's shots |
| 7 | 0xE5E0 | 0x48E3 | who dives, and the entry waves |
| 8 | 0xE600 | 0x8193 | the collisions |
| 9 | 0xE620 | 0x5E5E | the pace of the attacks |
| 10 | 0xE640 | 0x5848 | the enemy bullets |

The table of start addresses is at 0x4197, closed with 0x0000. Which routine each block wakes up was
checked by running the cartridge, and a test checks that every "task N" in the comments of the listing
is the block it passes (`tests/test_listado.py`).

## The phases of play

Task 5 runs one of 12 phases of play (0xE028, table 0x5357): 0, 6 and 7 normal; 1 the double ship; 2 the
ship caught in the beam rising; 3 a new ship coming in; 4 and 5 the captured ship on its boss; 8 the ship
coming back down when the boss holding the beam is shot in time; 9 the ship exploding; 10 FIGHTER
CAPTURED; 11 the rescued ship taking its place.

## The RAM

| address | what it is |
|---|---|
| 0xE000-0xE0FF | the variables: score at 0xE040-0xE043 (BCD), high score at 0xE001, the phase of play (0xE028), the stage (0xE075), the pace... |
| 0xE100-0xE115 | the four enemy explosions and the point signs |
| 0xE116 | the ship's explosion |
| 0xE120-0xE124 | the tractor beam |
| 0xE130, 0xE140 | the two shots and the eight bullets |
| 0xE180-0xE18F | what the sound engine sends to the PSG |
| 0xE190-0xE2D7 | the 41 voices of the sound engine |
| 0xE300-0xE3FF | the formation: who is in each of the 40 places and where they are |
| 0xE400-0xE4CF | the 13 flying objects, 16 bytes each |
| 0xE500-0xE65F | the blocks of the 11 tasks |
| 0xE780, 0xE700 | the sprite table, and its copy backwards |
| 0xE800 | room to build graphics (the formation, the challenge enemies) |
| 0xEF00-0xEFFF | the starfield: 8 rows of 32 characters |

A flying object: +0 type (1 captured ship, 2 boss, 3 butterfly, 4 bee, 5 transformed enemy), +1 step
counter, +2/+3 path, +4 state (bit 7 mirrored), +5 direction (0-31), +6 speed, +7/+8 y and x fractions,
+9 place in the formation, +10 repetitions, +11 bullets left, +12 escorts or colour, +13 requested
direction, +14/+15 return address of order 0x82.

## The tools

| | |
|---|---|
| `tools/z80trace.py`, `mkasm.py` | traces the flow from INIT, the interrupt and the 11 tasks, and writes the listing with the notes |
| `tools/cartucho_run.py` | the running cartridge: the Z80 in Python with the BIOS, frame by frame |
| `tools/formatos.py` | the graphics script, the title screen, the starfield and the stages, read from the ROM |
| `tools/sonidos.py` | the sound engine in Python, checked against the cartridge and turned into MP3 |
| `tools/piloto.py` | the player behind the GIFs, with rewind |
| `tools/imagenes.py` | the pictures and the GIFs |
