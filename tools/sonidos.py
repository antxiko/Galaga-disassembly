#!/usr/bin/env python3
"""Los sonidos y las musicas del cartucho: el motor de 0x9020 escrito en Python, leyendo las partituras de la ROM,
y cotejado con el motor ejecutado.

El motor (sonido, 0x9020) corre una vez por cuadro:
  1. manda al PSG lo que dejo el cuadro anterior en 0xE180 (por canal: periodo bajo, alto, volumen, ruido) y R7;
  2. la explosion de la nave (la voz 1, 0xE198): 1 = la envolvente larga (0x901A) y el ruido 0x0A; 2 = el periodo
     del ruido cambia cada cuadro; si no, la envolvente corta (0x901D) si alguna nota la pidio (0xE18C);
  3. borra 0xE180-0xE18F y repasa las 41 voces de 0xE190 (8 bytes: estado, duracion, cuenta, volumen, partitura,
     vuelta): la de numero mas bajo coge el canal C, la siguiente el B, la siguiente el A; las demas no suenan.
Una partitura (punteros en 0x9198) son bytes: menos de 0xD0 una nota (nibble alto = una de las 12 de 0x91EA,
0xE_ = silencio; nibble bajo = cuantas veces se divide el periodo entre 2); 0xD0-0xEF la duracion en cuadros de las
notas que siguen; 0xF0 llama a un trozo (vuelve con 0xF1), 0xF2 el volumen, 0xF3/0xF4 volumen +1/-1, 0xF5 fin.

Motor.cuadro() hace eso mismo; captura() pide las voces en el titulo del cartucho ejecutado (tools/cartucho_run.py)
y apunta lo que escribe al PSG con WRTPSG. Los dos tienen que dar lo mismo, cuadro a cuadro.

Uso: sonidos.py [carpeta_mp3]   (sin carpeta solo coteja)
"""
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)

VOCES = 0xE190
PARTITURAS = 0x9198
NOTAS = 0x91EA
N_VOCES = 41

# lo que se escucha junto: (nombre, voces, cuadros como mucho)
PIEZAS = [("inicio", [24, 25, 26], 900), ("desafio", [27, 28, 29], 900),
          ("captura", [21, 22, 23], 900), ("resultados", [38, 39, 40], 900),
          ("perfecto", [31, 32, 33], 900), ("bonus", [34, 35, 37], 900),
          ("nave_extra", [3, 4, 16], 600), ("disparo", [0], 120), ("rayo", [5], 360),
          ("nave_atrapada", [6], 360), ("nave_explota", [1, 2, 7, 9, 19, 20], 600),
          ("abeja", [10], 120), ("mariposa", [11], 120), ("jefe_tocado", [13], 120),
          ("jefe_cae", [12], 120), ("capturada_cae", [8, 17, 18], 300), ("transforma", [14], 300),
          ("salida", [15], 300), ("insignia", [30], 120), ("bonus_cuenta", [36], 120)]


class Motor:
    def __init__(self, m):
        self.m = m                       # 64 KB: la ROM en 0x4000 y la RAM del sonido

    def w(self, a):
        return self.m[a] | (self.m[a + 1] << 8)

    def cuadro(self):
        """Un cuadro del motor: devuelve las escrituras al PSG [(registro, valor)]."""
        m = self.m
        out = []
        hl, c, d = 0xE180, 8, 0
        ruido = 0
        for k in range(3):                                      # 0x9027
            out.append((d, m[hl]))
            out.append((d + 1, m[hl + 1]))
            d += 2
            out.append((c, m[hl + 2]))
            c += 1
            ruido |= (m[hl + 3] & 1) << k                      # rr (hl) / rr a
            m[hl + 3] >>= 1
            hl += 4
        out.append((7, 0x80 | ((~ruido & 7) << 3)))
        e = m[0xE198]                                           # 0x9056: la explosion de la nave
        if e == 1:
            out += [(11, 0xF8), (12, 0x28), (13, 0x00)]
            m[0xE18D], m[0xE18E] = 0xFF, 0x0A
            out.append((6, m[0xE18E]))
        elif e == 2:
            v = m[0xE18D]
            m[0xE18D] = (v - 1) & 0xFF
            if v >= 0xEC:
                m[0xE18E] = (m[0xE18E] + 8) & 0xFF
            else:
                m[0xE18E] = (m[0xE18E] - 2) & 0xFF
            out.append((6, m[0xE18E]))
        elif m[0xE18C]:
            out += [(11, 0xD4), (12, 0x06), (13, 0x00)]
        m[0xE180:0xE190] = bytes(16)                            # 0x908D
        self.canales = 3
        for n in range(N_VOCES):                                # 0x9095
            v = VOCES + 8 * n
            if m[v]:
                self.voz(v, PARTITURAS + 2 * n)
        return out

    def voz(self, v, tabla):                                    # 0x90B1
        m = self.m
        if m[v] == 1:
            m[v] = 2
            m[v + 2] = 0xFE
            m[v + 4], m[v + 5] = m[tabla], m[tabla + 1]
        m[v + 2] = (m[v + 2] + 1) & 0xFF
        if m[v + 2] < m[v + 1]:
            return self.canal(v)
        m[v + 2] = 0
        de = self.w(v + 4)
        while True:                                             # 0x90D4
            a = m[de]
            de = (de + 1) & 0xFFFF
            if a < 0xD0:                                        # voz_nota (0x913D)
                m[v + 4], m[v + 5] = de & 0xFF, de >> 8
                if m[v + 3] & 0x60:
                    m[0xE18C] = m[v + 3] & 0x60
                return self.canal(v)
            if a < 0xF0:                                        # 0x9110: la duracion
                m[v + 1] = a - 0xD0
                continue
            o = a & 0x0F
            if o == 0:                                          # 0x90F4: llamar
                vuelta = de + 2
                m[v + 6], m[v + 7] = vuelta & 0xFF, vuelta >> 8
                de = self.w(de)
            elif o == 1:                                        # 0x9107: volver
                de = self.w(v + 6)
            elif o == 2:                                        # 0x911B: el volumen
                m[v + 3] = m[de]
                de += 1
            elif o == 3:
                m[v + 3] = (m[v + 3] + 1) & 0xFF
            elif o == 4:
                m[v + 3] = (m[v + 3] - 1) & 0xFF
            elif o == 5:                                        # 0x9135: fin
                m[v] = 0
                return
            else:
                raise ValueError("orden 0x%02X en 0x%04X" % (a, de - 1))

    def canal(self, v):                                         # voz_canal (0x914A)
        m = self.m
        self.canales -= 1
        if self.canales < 0:
            return
        vol = m[v + 3]
        nota = m[self.w(v + 4) - 1]
        if nota & 0xF0 == 0xE0:
            per = 0
        else:
            per = self.w(NOTAS + 2 * (nota >> 4))
            veces = nota & 0x0F or 256
            per >>= min(veces, 16)
        c = 0xE180 + 4 * self.canales
        m[c], m[c + 1], m[c + 2], m[c + 3] = per & 0xFF, per >> 8, vol & 0x1F, vol >> 7


def lee(voces, limite, m0=None):
    """El motor en Python con las voces pedidas, desde la RAM m0 (o vacia): escrituras al PSG por cuadro."""
    from cartucho_run import rom_de
    m = bytearray(0x10000)
    rom = open(rom_de("ga"), "rb").read()
    m[0x4000:0x4000 + len(rom)] = rom
    if m0 is not None:
        m[0xE000:0xF000] = m0[0xE000:0xF000]
    for n in voces:
        m[VOCES + 8 * n] = 1
    mo = Motor(m)
    cuadros = []
    for _ in range(limite):
        cuadros.append(mo.cuadro())
        if all(m[VOCES + 8 * n] == 0 for n in voces):
            cuadros.append(mo.cuadro())                         # lo del ultimo cuadro sale en el siguiente
            break
    return cuadros


def captura(voces, limite):
    """Las voces pedidas en el titulo del cartucho ejecutado; lo que escribe al PSG cada cuadro."""
    from cartucho_run import Cartucho
    g = Cartucho()
    escr = []
    base = g._bios

    def bios():
        if g.pc == 0x0093 and g.a & 15 < 14:      # R14/R15 son el puerto de mandos, no el sonido
            escr.append((g.a & 15, g.e))
        base()
    g._bios = bios
    g.arranca()
    g.cuadros(200)
    m0 = bytes(g.mem)
    for n in voces:
        g.mem[VOCES + 8 * n] = 1
    cuadros = []
    escr.clear()
    for _ in range(limite):
        g.un_cuadro()
        cuadros.append(list(escr))
        escr.clear()
        if all(g.mem[VOCES + 8 * n] == 0 for n in voces):
            g.un_cuadro()
            cuadros.append(list(escr))
            break
    return cuadros, m0


def coteja(piezas=PIEZAS):
    malos = 0
    for nombre, voces, limite in piezas:
        cap, m0 = captura(voces, limite)
        dec = lee(voces, limite, m0)
        # el primer cuadro del cartucho manda lo que habia antes de pedir: se cotejan desde el segundo
        ok = cap[1:] == dec[1:len(cap)] and len(cap) == len(dec)
        print("%-15s voces %-22s %4d cuadros  %s" % (nombre, voces, len(dec), "OK" if ok else "DISTINTO"))
        if not ok:
            malos += 1
            for k, (a, b) in enumerate(zip(cap, dec)):
                if k and a != b:
                    print("   cuadro", k, "motor", a, "lectura", b)
                    break
            else:
                print("   largos", len(cap), len(dec))
    return malos


def mp3s(carpeta):
    import psg_sintesis as ps
    os.makedirs(carpeta, exist_ok=True)
    for nombre, voces, limite in PIEZAS:
        cuadros = lee(voces, limite)
        assert not ps.sonido_mudo(cuadros), nombre
        ruta = os.path.join(carpeta, nombre + ".mp3")
        ps.a_mp3(ps.sintetiza(cuadros, 60, {7: 0xB8}), ruta)
        print(ruta, len(cuadros), "cuadros")


if __name__ == "__main__":
    malos = coteja()
    if len(sys.argv) > 1:
        mp3s(sys.argv[1])
    sys.exit(1 if malos else 0)
