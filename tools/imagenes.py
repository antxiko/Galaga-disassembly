#!/usr/bin/env python3
"""Las imagenes de la web. Las fijas, leidas de la ROM con tools/formatos.py; las animadas, el cartucho ejecutado
en tools/cartucho_run.py, jugado por tools/piloto.py y pintado con tools/vdp.py.

    titulo.png             el titulo: formatos.vram_titulo(), cotejada con el cartucho (x2; titulo_1x1.png)
    enemigos.png           las 8 posturas de la nave, la nave capturada, el jefe, el jefe tocado, la mariposa y la
                           abeja, con sus colores (0x5A75) (x3; _1x1)
    desafio.png            los 8 enemigos de las fases de desafio (enemigo_desafio, 0x95C6), con su color (x3; _1x1)
    otros.png              los demas dibujos que salen en la partida, con el color con que se han visto, y los
                           carteles de puntos de 0x8827 (x3; _1x1)
    rayo.png               el rayo tractor abierto, de la tabla 0x88C8 (x4; _1x1)
    caracteres.png         los tres bancos de 256 caracteres con sus colores (x2; _1x1)
    partida.gif            de la barra al final de la fase 1
                           (la sesion jugada se guarda en work/sesion.pkl; se borra para jugarla otra vez)
    desafio.gif            la primera fase de desafio entera
    transforma.gif         un enemigo que baja, para, parpadea y se parte en tres
    captura.gif            el rayo del jefe y la nave atrapada (si el piloto la pierde asi)
    usos_sprites.json      cada dibujo visto en los sprites de 0xE780: con que color

Las GIF van al ritmo del MSX (60 cuadros por segundo; se guarda uno de cada dos con su duracion doble).

Uso: imagenes.py <carpeta>
"""
import json
import os
import sys
import zlib

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from cartucho_run import Cartucho, pulsa  # noqa: E402
import formatos as F  # noqa: E402
import piloto  # noqa: E402
import vdp  # noqa: E402

SPR = 0x3800                            # la tabla de dibujos de sprite (R6 = 7)
USOS = {}                               # (dibujo, color) -> veces


def guarda_doble(im1, sal, nombre, escala):
    from PIL import Image
    im1.save(os.path.join(sal, nombre + "_1x1.png"))
    im1.resize((im1.width * escala, im1.height * escala), Image.NEAREST).save(os.path.join(sal, nombre + ".png"))


def dibujo16(v, pat, color, im, x, y):
    """El sprite de 16x16 `pat` de la VRAM v: cuatro bloques de 8 (arriba izquierda, abajo izquierda, arriba
    derecha, abajo derecha)."""
    px = im.load()
    d = SPR + 8 * (pat & 0xFC)
    for c in range(2):
        for f in range(16):
            b = v[d + 16 * c + f]
            for k in range(8):
                if b & (0x80 >> k):
                    px[x + 8 * c + k, y + f] = vdp.PALETA[color]


def hoja(v, filas, sal, nombre):
    """filas: [[(dibujo, color), ...], ...]; cada sprite en una casilla de 18x18."""
    from PIL import Image
    ancho = max(len(f) for f in filas)
    im = Image.new("RGB", (ancho * 18, len(filas) * 18), (0, 0, 0))
    for j, fila in enumerate(filas):
        for i, (pat, col) in enumerate(fila):
            dibujo16(v, pat, col, im, 18 * i + 1, 18 * j + 1)
    guarda_doble(im, sal, nombre, 3)


def titulo(sal):
    r = F.Rom()
    v, regs, _ = F.vram_titulo(r)
    guarda_doble(vdp.imagen(bytes(v), regs, escala=1), sal, "titulo", 2)


def enemigos(sal):
    """Dibujo = (tipo - 1) x 32 + postura x 4 (0x4E9C); el color, 0x5A75 por tipo; la nave del jugador, blanca."""
    r = F.Rom()
    v = F.Graficos(r).monta()
    col = r.b(0x5A75, 4)
    filas = [[(4 * p, 15) for p in range(8)],                     # la nave
             [(4 * p, col[0]) for p in range(8)],                 # la nave capturada (tipo 1)
             [(32 + 4 * p, col[1]) for p in range(8)],            # el jefe (tipo 2)
             [(32 + 4 * p, 4) for p in range(8)],                 # el jefe tocado: azul (0x50D2)
             [(64 + 4 * p, col[2]) for p in range(8)],            # la mariposa (tipo 3)
             [(96 + 4 * p, col[3]) for p in range(8)]]            # la abeja (tipo 4)
    hoja(v, filas, sal, "enemigos")


def desafio(sal):
    from PIL import Image
    r = F.Rom()
    im = Image.new("RGB", (8 * 18, 8 * 18), (0, 0, 0))
    for a in range(8):
        g = F.Graficos(r)
        v = g.monta()
        color = g.desafio(a)
        for p in range(8):
            dibujo16(v, 0x80 + 4 * p, color, im, 18 * p + 1, 18 * a + 1)
    guarda_doble(im, sal, "desafio", 3)


def otros(sal):
    """Los dibujos de 0xA0 en adelante vistos en la partida (con su color), y los carteles de 0x8827."""
    r = F.Rom()
    v = F.Graficos(r).monta()
    vistos = sorted({(p & 0xFC, c) for p, c in USOS if p >= 0xA0})
    carteles = [(r.m[0x8827 + 2 * k], r.m[0x8828 + 2 * k]) for k in range(15) if r.m[0x8827 + 2 * k]]
    hoja(v, [vistos[i:i + 8] for i in range(0, len(vistos), 8)] + [carteles], sal, "otros")
    json.dump([{"dibujo": p, "color": c, "veces": USOS[(p, c)]} for p, c in sorted(USOS)],
              open(os.path.join(sal, "usos_sprites.json"), "w", encoding="utf-8"), indent=1)


def caracteres(sal):
    from PIL import Image
    r = F.Rom()
    v = F.Graficos(r).monta()
    im = Image.new("RGB", (3 * 16 * 9 + 2 * 6, 16 * 9), (40, 40, 40))
    px = im.load()
    for banco in range(3):
        for n in range(256):
            x0, y0 = banco * (16 * 9 + 6) + (n % 16) * 9, (n // 16) * 9
            for f in range(8):
                d = 0x800 * banco + 8 * n + f
                b, c = v[d], v[0x2000 + d]
                fg, bg = vdp.PALETA[c >> 4], vdp.PALETA[c & 15]
                for k in range(8):
                    px[x0 + k, y0 + f] = fg if b & (0x80 >> k) else bg
    guarda_doble(im, sal, "caracteres", 2)


def rayo(sal):
    """El rayo tractor abierto (rayo_abre, 0x889B): 7 filas de 6 caracteres seguidos desde el de la tabla 0x88C8,
    desde la fila 15 de la pantalla (0x19E0): la primera en el segundo tercio, las demas en el tercero."""
    from PIL import Image
    r = F.Rom()
    v = F.Graficos(r).monta()
    im = Image.new("RGB", (6 * 8, 7 * 8), (0, 0, 0))
    px = im.load()
    for largo in range(7):
        banco = (15 + largo) // 8
        for k in range(6):
            ch = r.m[0x88C8 + largo] + k
            for f in range(8):
                d = 0x800 * banco + 8 * ch + f
                b, c = v[d], v[0x2000 + d]
                for x in range(8):
                    px[8 * k + x, 8 * largo + f] = vdp.PALETA[c >> 4] if b & (0x80 >> x) else vdp.PALETA[c & 15]
    guarda_doble(im, sal, "rayo", 4)


# ---------------------------------------------------------------------------------------------------------
# La sesion jugada
# ---------------------------------------------------------------------------------------------------------

def sesion(fases=5, tope=12000):
    """Desde la barra hasta empezar la fase `fases` + 1. Cada cuadro: el estado; uno de cada dos, la VRAM."""
    g = Cartucho()
    g.arranca()
    g.cuadros(120)
    pulsa(g, ["espacio"])
    g.cuadros(5)
    pulsa(g, [])

    def cada(g):
        m = g.mem
        e = {"cuadro": g.cuadro, "fase": m[0xE075], "juego": m[0xE028],
             "tipos": [m[0xE400 + 16 * k] for k in range(13)], "rayo": m[0xE120]}
        if g.cuadro % 2 == 0:
            e["vram"] = zlib.compress(bytes(g.vdp.vram), 1)
            e["regs"] = bytes(g.vdp.regs[:8])
            e["sat"] = bytes(m[0xE780:0xE800])
        return e

    hecho = []
    while len(hecho) < tope and not (hecho and hecho[-1]["fase"] >= fases):
        hecho += piloto.jugar(g, 600, cada)
    print("sesion", len(hecho), "cuadros, fase", hecho[-1]["fase"])
    return hecho


def apunta(sat):
    for s in range(32):
        y, pat, col = sat[4 * s], sat[4 * s + 2], sat[4 * s + 3] & 0x0F
        if y < 0xC0 and col:
            USOS[(pat & 0xFC, col)] = USOS.get((pat & 0xFC, col), 0) + 1


def gif_de(cuadros, desde, hasta, ruta):
    gif = vdp.Gif()
    for c in cuadros[max(0, desde):hasta + 1]:
        if "vram" in c:
            gif.pon(vdp.imagen(zlib.decompress(c["vram"]), c["regs"], escala=2), 2)
    gif.guarda(ruta)
    return len(gif)


def primero(cuadros, cond, desde=0):
    for i in range(max(0, desde), len(cuadros)):
        if cond(cuadros[i]):
            return i
    return None


def cortes(sal, cuadros):
    hechos = {}
    for c in cuadros:
        if "sat" in c:
            apunta(c["sat"])
    # 0xE075 se cuenta al empezar cada fase: 1 en la primera; la de desafio es la tercera
    f1 = primero(cuadros, lambda e: e["fase"] >= 2) or len(cuadros) - 1
    hechos["partida"] = gif_de(cuadros, 0, f1 + 60, os.path.join(sal, "partida.gif"))
    a = primero(cuadros, lambda e: e["fase"] == 3)
    b = primero(cuadros, lambda e: e["fase"] == 4)
    if a is not None and b is not None:
        hechos["desafio"] = gif_de(cuadros, a - 30, b + 30, os.path.join(sal, "desafio.gif"))
    i = primero(cuadros, lambda e: 5 in e["tipos"])
    if i is not None:
        j = primero(cuadros, lambda e: 5 not in e["tipos"], i) or i + 400
        hechos["transforma"] = gif_de(cuadros, i - 60, j + 30, os.path.join(sal, "transforma.gif"))
    i = primero(cuadros, lambda e: e["rayo"])
    if i is not None:
        j = primero(cuadros, lambda e: not e["rayo"], i) or i + 300
        hechos["captura"] = gif_de(cuadros, i - 60, j + 120, os.path.join(sal, "captura.gif"))
    return hechos


def main():
    sal = sys.argv[1]
    os.makedirs(sal, exist_ok=True)
    titulo(sal)
    enemigos(sal)
    desafio(sal)
    caracteres(sal)
    rayo(sal)
    import pickle
    cache = os.path.join(AQUI, "..", "work", "sesion.pkl")
    if os.path.exists(cache):
        cuadros = pickle.load(open(cache, "rb"))
    else:
        cuadros = sesion()
        pickle.dump(cuadros, open(cache, "wb"))
    print(cortes(sal, cuadros))
    otros(sal)


if __name__ == "__main__":
    main()
