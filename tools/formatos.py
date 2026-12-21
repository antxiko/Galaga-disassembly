#!/usr/bin/env python3
"""Los datos del cartucho leidos de la ROM, sin ejecutar el juego.

Cada funcion hace lo que hace la rutina del cartucho que se nombra, sobre los bytes de la ROM:

  Graficos(r).monta()   monta_graficos (0x959C): el guion de 0x980C copia bloques de 8 bytes de los dibujos de
                        0x997B, salta, gira (0x96A4) y refleja (0x96F5) con las 13 ordenes de 0x95FD, sube a la VRAM
                        lo montado en 0xE800 (orden 10) y pinta la tabla de colores (colores, 0x98AE)
  Graficos.desafio(a)   enemigo_desafio (0x95C6): los dibujos del enemigo a (0-7) a la VRAM 0x3C00 y su color
  fases(r)              fase_nueva (0x5AF7): de cada fase, los 6 bytes de nibbles de 0x5C0D o, cada cuarta, el desafio
  rutas_oleada(r, k)    las 5 oleadas de 8 bytes de cada uno de los 3 juegos de 0x4C36
  listas_entrada(r)     las listas de 0x4CB8 (casilla y tipo de quien entra)
  ruta_vuelo(...)       vuela_uno (0x4D28): los pasos de un objeto que sigue una ruta, con la tabla de 0x9FA0

tests/test_formatos.py coteja cada cosa con el cartucho ejecutado (tools/cartucho_run.py).
"""
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)


class Rom:
    def __init__(self):
        from cartucho_run import rom_de
        rom = open(rom_de("ga"), "rb").read()
        self.m = bytearray(0x10000)
        self.m[0x4000:0x4000 + len(rom)] = rom

    def b(self, a, n=1):
        return bytes(self.m[a:a + n])

    def w(self, a):
        return self.m[a] | (self.m[a + 1] << 8)


REGS_PARTIDA = 0x8AB2
REGS_TITULO = 0x8ABA


class Graficos:
    """Las rutinas de 0x959C-0x9790 con sus registros: IY el guion, IX el origen, DE el destino."""

    def __init__(self, r):
        self.m = bytearray(r.m)
        self.vram = bytearray(0x4000)
        self.iy = self.ix = self.de = 0

    # --- los bloques -------------------------------------------------------
    def copia(self, n):                       # copia_bloques (0x9617)
        k = 8 * n
        for i in range(k):
            self.m[(self.de + i) & 0xFFFF] = self.m[(self.ix + i) & 0xFFFF]
        self.ix = (self.ix + k) & 0xFFFF
        self.de = (self.de + k) & 0xFFFF

    def salta(self, n):                       # salta_bloques (0x9628)
        self.de = (self.de + 8 * n) & 0xFFFF

    def gira_90(self, off):                   # 0x96A4: la columna k (desde la izquierda) pasa a ser la fila k
        src = [self.m[(self.de + off + i) & 0xFFFF] for i in range(8)]
        for k in range(8):
            a = 0
            for j in range(8):                # rlc (hl) / rra: la fila 0 acaba en el bit 0
                a = (a >> 1) | (((src[j] >> (7 - k)) & 1) << 7)
            self.m[self.de] = a
            self.de = (self.de + 1) & 0xFFFF

    def refleja(self, off):                   # 0x96F5: cada fila al reves
        for i in range(8):
            v = self.m[(self.de + off) & 0xFFFF]
            self.m[self.de] = int("{:08b}".format(v)[::-1], 2)
            self.de = (self.de + 1) & 0xFFFF

    def refleja_corre(self, off):             # 0x96E1: reflejado y un pixel a la izquierda
        self.refleja(off)
        for i in range(8):
            d = (self.de - 8 + i) & 0xFFFF
            self.m[d] = (self.m[d] << 1) & 0xFF

    def palabra(self):
        v = self.m[self.iy] | (self.m[self.iy + 1] << 8)
        self.iy += 2
        return v

    # --- las ordenes ---------------------------------------------------------
    def orden_0(self):                        # monta_enemigo (0x9633)
        self.copia(2)
        if self.m[self.ix] == 0xFF:
            self.ix += 1
            self.copia(6)
        else:
            self.orden_5()
            self.copia(4)
        if self.m[self.ix] == 0xFF:           # 0x9655: 192 bytes de 0xF000 detras
            for i in range(0xC0):
                self.m[self.de + i] = self.m[0xF000 + i]
            self.de += 0xC0
            return
        for _ in range(6):                    # 0x965E: tres veces dos tandas de cuatro giros
            for off in (-0x38, -0x30, -0x50, -0x48):
                self.gira_90(off)

    def orden_1(self):                        # 0x9680
        self.copia(1)
        d0 = self.de
        self.de = d0 + 8
        self.gira_90(-0x10)
        self.gira_90(-0x08)
        self.de = d0
        self.gira_90(0x10)
        self.de = (self.de + 0x10) & 0xFFFF

    def orden_2(self):                        # 0x96B7
        self.salta(1)
        self.copia(2)
        for off in (-0x08, -0x18, -0x28):
            self.refleja(off)

    def orden_3(self):                        # 0x96C3
        self.copia(3)
        for off in (-0x08, -0x18, -0x28):
            self.refleja(off)

    def orden_4(self):                        # 0x96F0
        self.refleja_corre(-0x08)

    def orden_5(self):                        # 0x96D9
        self.refleja_corre(-0x10)
        self.refleja_corre(-0x10)

    def orden_6(self):                        # 0x9732
        self.copia(1)
        self.salta(1)
        self.copia(1)
        self.salta(1)

    def orden_7(self):                        # 0x9746
        self.copia(1)
        self.salta(1)
        for i in range(8):
            self.m[self.de + i] = self.m[self.de - 0x20 + i]
        self.de += 8
        self.salta(1)

    def orden_8(self):                        # 0x975E
        self.ix = self.palabra()

    def orden_9(self):                        # 0x9765
        self.de = self.palabra()

    def orden_10(self):                       # 0x9775: 2 KB de 0xE800 a la VRAM
        d = self.palabra()
        self.vram[d:d + 0x800] = self.m[0xE800:0xF000]

    def orden_11(self):                       # 0x9784
        self.m[0xE800:0xF300] = bytes(0xB00)
        self.de = 0xE800

    def orden_12(self):                       # 0x9706: siete copias de 48 bytes, cada una un pixel mas a la derecha
        for _ in range(7):
            d0 = self.de
            for i in range(0x30):
                self.m[d0 + i] = self.m[d0 - 0x30 + i]
            self.de = d0 + 0x30
            # 0x971D: seis columnas de 8 filas; A y A' se cruzan en cada columna (ex af,af')
            a, cy, a_, cy_ = 0, 0, 0, 0             # xor a / ex af,af' / xor a: los dos a 0, sin acarreo
            hl = d0
            for _c in range(6):
                a, cy, a_, cy_ = a_, cy_, a, cy    # ex af,af' tambien cruza el acarreo
                for _f in range(8):
                    a, cy = (a >> 1) | (cy << 7), a & 1           # rr a
                    v = self.m[hl]
                    self.m[hl], cy = (v >> 1) | (cy << 7), v & 1   # rr (hl)
                    hl += 1
                a, cy = (a >> 1) | (cy << 7), a & 1               # rr a

    def monta(self):
        self.iy = 0x980C
        ordenes = [self.orden_0, self.orden_1, self.orden_2, self.orden_3, self.orden_4, self.orden_5,
                   self.orden_6, self.orden_7, self.orden_8, self.orden_9, self.orden_10, self.orden_11,
                   self.orden_12]
        while True:
            b = self.m[self.iy]
            self.iy += 1
            if b == 0:
                break
            n = b & 0x3F
            if b & 0x80:
                ordenes[n]()
            elif b & 0x40:
                self.copia(n)
            else:
                self.salta(n)
        self.colores()
        return self.vram

    def colores(self):                        # 0x98AE
        d, hl = 0x98E6, 0x2000
        while True:
            a = self.m[d]
            d += 1
            if a == 0:
                return
            n = ((((a & 0x70) >> 4) + 1) * 64) if a & 0x80 else (((a & 0x70) >> 4) + 1)
            self.vram[hl:hl + n] = bytes([(a & 0x0F) << 4]) * n
            hl += n

    def desafio(self, a):                     # enemigo_desafio (0x95C6)
        p = self.m[0x95ED + 2 * a] | (self.m[0x95EE + 2 * a] << 8)
        color = self.m[p]
        self.ix = p + 1
        self.de = 0xF000
        self.orden_0()
        self.vram[0x3C00:0x3D00] = self.m[0xF000:0xF100]
        return color


def azar(m):
    """azar (0x8AC2): la semilla de 0xE007-0xE008."""
    l, h = m[0xE007], m[0xE008]
    l = (4 * l + l + 1) & 0xFF
    cy = h >> 7
    h = (h << 1) & 0xFF
    a = cy ^ (0 if h & 0x20 else 1)
    h = (a + h) & 0xFF
    m[0xE007], m[0xE008] = l, h
    return h ^ l


def campo_estrellas(m):
    """campo_estrellas (0x59C4): la copia del fondo de 0xEF00 (8 filas de 32 que se repiten)."""
    for _ in range(30):
        azar(m)
    for k, b in enumerate(range(0x18, 0, -1)):              # 0x59CB: la primera fila
        a = (azar(m) & 3) + 0x20
        if b & 1:
            a += 4
        m[0xEF01 + k] = a
    for k in range(0xDF):                                   # 0x59E1: cada una, la de arriba con la fase siguiente
        a = m[0xEF01 + k]
        if a:
            a = (a & 0xFC) | ((a + 1) & 3)
        m[0xEF21 + k] = a
    for b in range(0x18, 0, -1):                            # 0x59FD: 24 huecos verticales
        a = azar(m)
        n = (a & 3) + 3
        l = ((a & 0xE0) + b) & 0xFF
        while n:
            m[0xEF00 + l] = 0
            l = (l + 0x20) & 0xFF
            n -= 1
    m[0xEF01] = m[0xEF02] = 0                               # 0x5A17


def cifras(v, hl, datos, blancos, base=0x30):
    """cifras (0x8A54): los bytes BCD en la VRAM HL; los `blancos` primeros ceros, en blanco (caracter 0)."""
    for byte in datos:
        for nib in (byte >> 4, byte & 0x0F):
            if nib == 0:
                blancos -= 1
                v[hl] = 0 if blancos >= 0 else base
            else:
                blancos = 0
                v[hl] = nib + base
            hl += 1


def texto(r, v, p):
    """texto (0x8A7E): [VRAM][largo][caracteres]; devuelve lo que sigue."""
    d, n = r.w(p), r.m[p + 2]
    v[d:d + n] = r.m[p + 3:p + 3 + n]
    return p + 3 + n


def letras_titulo(r, v):
    """letras_titulo (0x9790): cada par de bytes, 32 filas de 8 pixeles (cada bit, 4 de ancho y 4 de alto)."""
    out = bytearray()
    for k in range(3):
        p = r.w(0x97EC + 2 * k)
        for _ in range(4):                                  # letras_amplia (0x97C2)
            b, c = r.m[p], r.m[p + 1]
            p += 2
            for _ in range(8):
                b, c = c, b
                a = (0xF0 if c & 0x80 else 0) | (0x0F if c & 0x40 else 0)
                c = (c << 2) & 0xFF
                out += bytes([a]) * 4
    v[0x0500:0x0500 + len(out)] = out


def vram_titulo(r):
    """La VRAM del titulo (0x88F4), sin el parpadeo de las estrellas: los graficos de la partida, las letras grandes,
    los colores de SCREEN 1, el fondo de estrellas en todo el ancho, los marcadores y los 10 textos de 0x891B."""
    g = Graficos(r)
    v = g.monta()
    m = bytearray(r.m)
    m[0xE000:] = bytes(0x2000)                              # la RAM a cero al encender
    campo_estrellas(m)                                      # prepara (0x59BC) lo llama y, sin ret, sigue en el: dos veces
    campo_estrellas(m)
    letras_titulo(r, v)
    v[0x1C00:0x1C1A] = r.b(0x97F2, 26)
    for f in range(24):                                     # fondo_titulo (0x8A25)
        fila = m[0xEF00 + 32 * (f % 8):0xEF00 + 32 * (f % 8) + 16]
        v[0x1800 + 32 * f:0x1800 + 32 * f + 16] = fila
        v[0x1810 + 32 * f:0x1810 + 32 * f + 16] = fila
    for k in range(32):                                     # sprites_fuera (0x89E5): y = 0xE0
        v[0x1B00 + 4 * k] = 0xE0
    m[0xE002] = 3                                           # prepara (0x59BF): el record, 30000
    cifras(v, 0x1845, m[0xE041:0xE044], 4)                  # los puntos
    cifras(v, 0x1852, m[0xE002:0xE005], 4)                  # el record
    p = 0x891B
    for _ in range(10):
        p = texto(r, v, p)
    regs = bytearray(r.b(REGS_TITULO, 8))
    regs[1] = 0xE2                                          # espera_cuadro (0x4044): la pantalla encendida
    return v, bytes(regs), m


def fases(r, n=28):
    """fase_nueva (0x5AF7): para cada fase de 0xE075 (0 = la primera), ('desafio', k) o ('normal', 6 bytes)."""
    out = []
    f = 0
    for _ in range(n):
        c = f
        if (c + 2) & 3 == 0:
            out.append(("desafio", None))
        else:
            fila = c - ((c + 1) >> 2)
            out.append(("normal", r.b(0x5C0D + 6 * fila, 6)))
        f = f + 1 if f + 1 < 0x1B else 0x17
    return out


def nib(b):
    return b >> 4, b & 0x0F


if __name__ == "__main__":
    r = Rom()
    g = Graficos(r)
    v = g.monta()
    print("patrones", sum(1 for x in v[0:0x1800] if x), "colores", sum(1 for x in v[0x2000:0x3800] if x),
          "sprites", sum(1 for x in v[0x3800:0x4000] if x))
    for k, (t, d) in enumerate(fases(r, 12)):
        print(k, t, d.hex() if d else "")
