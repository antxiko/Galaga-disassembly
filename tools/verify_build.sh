#!/bin/sh
# Verificacion de reproducibilidad: ensambla un listado y comprueba que sale
# EXACTAMENTE el binario original, byte a byte.
#
# Es el criterio que decide si el desensamblado es fiable. Mientras esto no este
# en verde, cualquier modificacion del juego se hace a ciegas: no habria forma de
# saber si un cambio de comportamiento viene de lo que hemos tocado o de un error
# del propio desensamblado.
#
# Uso: verify_build.sh <listado.asm> <binario_original> <org> [espejo|sin] [carpeta de salida]
#
# Con "espejo": el cartucho es un solo chip de 16 KB que no decodifica la A13
# del Z80, asi que cada mitad de 8 KB se ve dos veces (0x4000 = 0x6000,
# 0x8000 = 0xA000). El listado cubre los 16 KB del chip (0x4000-0x5FFF y
# 0x8000-0x9FFF; pasmo rellena el hueco con ceros) y aqui se montan los 32 KB
# del volcado, como los ve el MSX.

set -e
ASM="$1"
ORIG="$2"
ORG="$3"
ESPEJO="$4"
OUT="${5:-${W:-work}}/$(basename "$ASM" .asm).bin"
ERR="$(dirname "$OUT")/pasmo.err"

echo "== ensamblando $ASM (org $ORG) =="
if ! pasmo --bin "$ASM" "$OUT" 2>"$ERR"; then
    echo "FALLO: pasmo no pudo ensamblar. Primeros errores:"
    head -20 "$ERR"
    exit 1
fi

if [ "$ESPEJO" = "espejo" ]; then
    python3 -c "import sys; b=open(sys.argv[1],'rb').read(); b=b+bytes(0x6000-len(b)); c1=b[0:0x2000]; c2=b[0x4000:0x6000]; open(sys.argv[1],'wb').write(c1+c1+c2+c2)" "$OUT"
    echo "  espejo     : 0x4000 -> 0x6000, 0x8000 -> 0xA000"
fi

SZ_A=$(wc -c < "$OUT" | tr -d ' ')
SZ_B=$(wc -c < "$ORIG" | tr -d ' ')
H_A=$(shasum -a 256 "$OUT"  | cut -d' ' -f1)
H_B=$(shasum -a 256 "$ORIG" | cut -d' ' -f1)

echo "  ensamblado : $SZ_A bytes  $H_A"
echo "  original   : $SZ_B bytes  $H_B"

if [ "$H_A" = "$H_B" ]; then
    echo "OK: reproducible byte a byte"
    exit 0
fi

echo "DIFIERE. Primeras discrepancias:"
cmp -l "$OUT" "$ORIG" 2>/dev/null | head -20 || true
echo "(total de bytes distintos: $(cmp -l "$OUT" "$ORIG" 2>/dev/null | wc -l | tr -d ' '))"
exit 1
