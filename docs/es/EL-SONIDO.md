# El sonido

## Los veinte sonidos

Cada uno sale de ejecutar el propio motor de sonido del cartucho, pasado a Python (`tools/sonidos.py`), y
convertido en sonido con un modelo del PSG. **Cotejados con el cartucho en marcha**: en los veinte, las
escrituras al PSG cuadro a cuadro son idénticas a las que hace nuestro Z80 cuando el cartucho lo toca
(`make musica` lo comprueba antes de hacer los MP3).

| sonido | voces | |
|---|---|---|
| el principio de la partida | 24, 25, 26 | <audio controls src="../audio/inicio.mp3"></audio> |
| fase de desafío | 27, 28, 29 | <audio controls src="../audio/desafio.mp3"></audio> |
| la nave capturada | 21, 22, 23 | <audio controls src="../audio/captura.mp3"></audio> |
| los resultados | 38, 39, 40 | <audio controls src="../audio/resultados.mp3"></audio> |
| fin de un desafío | 34, 35, 37 | <audio controls src="../audio/bonus.mp3"></audio> |
| fin de un desafío, con los 40 | 31, 32, 33 | <audio controls src="../audio/perfecto.mp3"></audio> |
| la cuenta del bonus | 36 | <audio controls src="../audio/bonus_cuenta.mp3"></audio> |
| nave de más | 3, 4, 16 | <audio controls src="../audio/nave_extra.mp3"></audio> |
| el disparo | 0 | <audio controls src="../audio/disparo.mp3"></audio> |
| el rayo tractor | 5 | <audio controls src="../audio/rayo.mp3"></audio> |
| la nave atrapada por el rayo | 6 | <audio controls src="../audio/nave_atrapada.mp3"></audio> |
| la nave explota | 1, 2, 7, 9, 19, 20 | <audio controls src="../audio/nave_explota.mp3"></audio> |
| abeja tocada | 10 | <audio controls src="../audio/abeja.mp3"></audio> |
| mariposa tocada | 11 | <audio controls src="../audio/mariposa.mp3"></audio> |
| jefe tocado una vez | 13 | <audio controls src="../audio/jefe_tocado.mp3"></audio> |
| jefe derribado | 12 | <audio controls src="../audio/jefe_cae.mp3"></audio> |
| cae la nave capturada | 8, 17, 18 | <audio controls src="../audio/capturada_cae.mp3"></audio> |
| sale un enemigo a transformarse | 14 | <audio controls src="../audio/transforma.mp3"></audio> |
| un enemigo se parte en tres, o vuelve a volar desde el estado 8 | 15 | <audio controls src="../audio/salida.mp3"></audio> |
| una insignia | 30 | <audio controls src="../audio/insignia.mp3"></audio> |

## El motor: 41 voces para tres canales

`sonido` (0x9020) corre una vez por cuadro dentro de la interrupción. Primero manda al PSG lo que dejó el
cuadro anterior en 0xE180 (periodo, volumen y ruido de cada canal); después lo borra y repasa **41 voces**
de 8 bytes en 0xE190: estado, duración, cuenta, volumen, puntero a la partitura y dirección de vuelta. Para
tocar un sonido, el juego solo escribe un 1 en el estado de sus voces.

Las voces se recorren de la 0 a la 40 y las primeras que suenan se quedan los canales libres: el C, luego
el B y luego el A (`voz_canal`, 0x914A). Así que el orden es la prioridad: el disparo (la voz 0) suena
siempre, y una música pierde sus canales mientras hay efectos.

Una partitura (punteros en 0x9198) es una tira de bytes (`voz`, 0x90B1):

| byte | qué hace |
|---|---|
| menos de 0xD0 | una nota: el nibble alto es la nota (0xE_ silencio), el bajo la octava |
| 0xD0-0xEF | la duración en cuadros de las notas que siguen |
| 0xF0, 0xF1 | llamar a un trozo de partitura compartido y volver |
| 0xF2 | volumen (con bits para la envolvente y el ruido) |
| 0xF3, 0xF4 | volumen + 1, volumen - 1 |
| 0xF5 | fin |

El periodo de cada nota sale de una tabla de las doce notas de la octava más grave (0x91EA), partido por
2 tantas veces como dice la octava. La explosión de la nave (la voz 1) además mueve la envolvente y un
ruido cuyo periodo sube y luego baja (0x9056).
