# The sound

## The twenty sounds

Each one made by running the cartridge's own sound engine, transcribed to Python (`tools/sonidos.py`), and
turned into sound with a model of the PSG. **Checked against the running cartridge**: for each of the
twenty, the writes to the PSG frame by frame are identical to the ones our Z80 makes when the cartridge
plays it (`make musica` checks that before making the MP3s).

| sound | voices | |
|---|---|---|
| the start of the game | 24, 25, 26 | <audio controls src="audio/inicio.mp3"></audio> |
| challenging stage | 27, 28, 29 | <audio controls src="audio/desafio.mp3"></audio> |
| the ship is captured | 21, 22, 23 | <audio controls src="audio/captura.mp3"></audio> |
| the results | 38, 39, 40 | <audio controls src="audio/resultados.mp3"></audio> |
| end of a challenge | 34, 35, 37 | <audio controls src="audio/bonus.mp3"></audio> |
| end of a challenge, with all 40 | 31, 32, 33 | <audio controls src="audio/perfecto.mp3"></audio> |
| the bonus count | 36 | <audio controls src="audio/bonus_cuenta.mp3"></audio> |
| extra ship | 3, 4, 16 | <audio controls src="audio/nave_extra.mp3"></audio> |
| the shot | 0 | <audio controls src="audio/disparo.mp3"></audio> |
| the tractor beam | 5 | <audio controls src="audio/rayo.mp3"></audio> |
| the ship caught in the beam | 6 | <audio controls src="audio/nave_atrapada.mp3"></audio> |
| the ship explodes | 1, 2, 7, 9, 19, 20 | <audio controls src="audio/nave_explota.mp3"></audio> |
| a bee hit | 10 | <audio controls src="audio/abeja.mp3"></audio> |
| a butterfly hit | 11 | <audio controls src="audio/mariposa.mp3"></audio> |
| a boss hit once | 13 | <audio controls src="audio/jefe_tocado.mp3"></audio> |
| a boss shot down | 12 | <audio controls src="audio/jefe_cae.mp3"></audio> |
| the captured ship falls | 8, 17, 18 | <audio controls src="audio/capturada_cae.mp3"></audio> |
| an enemy leaves to transform | 14 | <audio controls src="audio/transforma.mp3"></audio> |
| an enemy splits in three, or sets off again from state 8 | 15 | <audio controls src="audio/salida.mp3"></audio> |
| an insignia | 30 | <audio controls src="audio/insignia.mp3"></audio> |

## The engine: 41 voices for three channels

`sonido` (0x9020) runs once per frame inside the interrupt. First it sends the PSG what the previous
frame left at 0xE180 (period, volume and noise of each channel); then it clears that and goes through
**41 voices** of 8 bytes at 0xE190: state, duration, count, volume, score pointer and return address.
To play a sound, the game just writes 1 in the state of its voices.

The voices are visited from 0 to 40 and the first ones that are playing take the free channels: C, then
B, then A (`voz_canal`, 0x914A). So the order is the priority: the shot (voice 0) always sounds, and a
piece of music loses its channels while there are effects.

A score (pointers at 0x9198) is a string of bytes (`voz`, 0x90B1):

| byte | what it does |
|---|---|
| below 0xD0 | a note: high nibble the note (0xE_ silence), low nibble the octave |
| 0xD0-0xEF | the duration in frames of the following notes |
| 0xF0, 0xF1 | call a shared piece of score and come back |
| 0xF2 | volume (with bits for the envelope and the noise) |
| 0xF3, 0xF4 | volume + 1, volume - 1 |
| 0xF5 | end |

The note's period comes from a table of the twelve notes of the lowest octave (0x91EA), halved as many
times as the octave says. The ship's explosion (voice 1) also drives the envelope and a noise whose
period goes up and then down (0x9056).
