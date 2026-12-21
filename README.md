# Galaga - commented disassembly

*(También [en español](README.es.md).)*

The commented disassembly of **Galaga** (Namcot, 1984) for the MSX: a 16 KB chip dumped as 32 KB, each 8 KB half seen twice.

- **100 %** of the binary explained: 10,239 bytes of code and 6,145 of named data; not one byte unassigned.
- **77.7 %** of the instructions commented, 666 routines and labels.
- The listing reassembles into the dump **byte for byte** (`make verify`).
- Every picture and sound comes from reading the ROM or running it on a Z80 written in Python (`make imagenes`, `make musica`); the graphics script, the title screen and the twenty sounds read from the ROM are checked against the running cartridge.
- Eleven cooperative tasks run inside the VDP interrupt; the score's GREAT at 7 million points is written into the colour table and never shows, measured in [SECRETS AND BUGS](docs/SECRETS-AND-BUGS.md).

The site: <https://antxiko.github.io/Galaga-disassembly/>
(in Spanish: <https://antxiko.github.io/Galaga-disassembly/es/>).

## Rebuilding it

The ROM image is not distributed. Put yours in the root as `galaga.rom` (sha1 `faa5aef2...`) and run `make`. The details are in [UNDER THE HOOD](docs/UNDER-THE-HOOD.md).

## Legal

The game belongs to Namco (Bandai Namco) and its rights holders. The licence in `LICENSE` covers only the tools, comments, analysis and documentation here. See [LEGAL-NOTICE.md](LEGAL-NOTICE.md).
