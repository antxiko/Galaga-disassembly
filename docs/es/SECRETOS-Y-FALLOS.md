# Secretos y fallos

## BY FUKASHI

En 0x9F96 la ROM dice, en ASCII, **BY FUKASHI**: la firma del programador. Está escondida dentro de la tabla
de pasos de vuelo (0x9F80 + velocidad x 32 + dirección): en la fila de la velocidad 0, que no se lee nunca,
porque `volando` (0x4F34) mira antes la velocidad y, si es 0, no mueve el objeto (0x4F3C). Esa fila lleva 22
bytes que parecen de un dibujo y después las diez letras. Los tests comprueban las dos cosas: los bytes de
la firma y el salto de 0x4F3C (`tests/test_listado.py`).

## Un GREAT que no ve nadie

Los puntos se escriben con seis cifras; los millones se pintan como marcas debajo, una por millón. A partir
de 7 millones de puntos, `bcd_pinta` (0x8649) debería escribir " GREAT" en su lugar (0x8675). Para buscar el
sitio suma 0x181A a HL (0x8667), pero entonces HL ya es una dirección de la pantalla (0x185F o 0x18BF, detrás
de las seis cifras): las seis letras van a 0x3079 y 0x30D9, en la **tabla de colores**. GREAT no sale nunca,
y dos caracteres del tercio de abajo se quedan con los colores cambiados.

Comprobado ejecutándolo: con los puntos puestos a 7.000.000 en mitad de una partida, las escrituras a la VRAM
van a 0x3079-0x307E y 0x30D9-0x30DE, y el marcador solo enseña 00 (los ceros de delante de las seis cifras
van en blanco).

## Código que nadie nombra

En 0x4F06, entre las órdenes de las rutas y la tabla de estados, hay 12 bytes que son código perfectamente
válido: `ld a,(0xE018) / and a / jp nz,0x4DEF / inc de / inc de / jp 0x4DE2` (saltarse un trozo de ruta
mientras la nave reaparece). Ningún salto, ninguna llamada y ninguna tabla apuntan ahí. El listado lo deja
como datos, con las instrucciones en el comentario.

## La tecla CTRL

La interrupción lee la fila 7 del teclado (STOP, ESC, TAB, RET...) con una máscara que depende de CTRL
(0x4122): con CTRL pulsado cuentan las ocho teclas; sin él, solo ESC, TAB, STOP y RET. Pero de todas ellas
el juego solo mira STOP, para la pausa, que está en las dos máscaras.
