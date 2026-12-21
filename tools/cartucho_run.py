#!/usr/bin/env python3
"""El cartucho ejecutado entero, cuadro a cuadro: el Z80 de tools/z80run.py con la BIOS de tools/bios.py.

La ROM es el volcado de 32 KB tal como lo ve el MSX (0x4000-0xBFFF, con los espejos).

El juego usa la BIOS para el VDP, el PSG y el teclado/mando. La interrupcion: el arranque deja "jp XXXX" en
H.KEYI (0xFD9A) y ese codigo NO vuelve (pone la pila en 0xF000 y sigue con el cuadro), asi que aqui la
interrupcion es meter la direccion de vuelta y saltar a H.KEYI.

El cuadro: 262 lineas de 228 ciclos (59.736, 60 Hz), con los ciclos de tools/ciclos.py. Las rutinas de la
BIOS no gastan ciclos: lo que se mide es el codigo del cartucho.

Lo que se apunta: cada direccion ejecutada (self.ejecutado) y cada byte de la ROM leido como dato (self.leido).
"""
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
sys.path.insert(0, AQUI)
from bios import Msx  # noqa: E402
from ciclos import ciclos  # noqa: E402

CICLOS_CUADRO = 228 * 262
ROMS = {"ga": ("galaga.rom", 0x4017)}

TECLA = {"espacio": (8, 0), "izq": (8, 4), "arriba": (8, 5), "abajo": (8, 6), "der": (8, 7),
         "f1": (6, 5), "f2": (6, 6), "f3": (6, 7), "f4": (7, 0), "f5": (7, 1), "shift": (6, 0),
         "stop": (7, 4), "esc": (7, 2), "ret": (7, 7), "z": (5, 7), "x": (5, 5)}
# el puerto de mandos (RDPSG 14), a nivel bajo: bit 0 arriba, 1 abajo, 2 izquierda, 3 derecha, 4 boton A
MANDO = {"arriba": 0, "abajo": 1, "izq": 2, "der": 3, "boton": 4, "boton2": 5}


def rom_de(variante):
    """La ROM; sin ella (un clon del repositorio), el binario que sale de `make verify`, igual byte a byte."""
    nombre = ROMS[variante][0]
    ruta = os.path.join(RAIZ, nombre)
    if os.path.exists(ruta):
        return ruta
    return os.path.join(RAIZ, "work", nombre.replace(".rom", ".bin"))


class Cartucho(Msx):
    def __init__(self, variante=None):
        self.variante = variante or "ga"
        nombre, self.init = ROMS[self.variante]
        rom = open(rom_de(self.variante), "rb").read()
        super().__init__(rom, 0x4000)
        self.rom = rom
        self.mem[0xFD9A:0xFDA4] = bytes([0xC9] * 10)
        self.mem[0xFCC1] = 0x00                # EXPTBL: ranura 0 sin expandir
        self.iff = True                       # la BIOS llama a INIT con las interrupciones abiertas
        self.ciclos = 0
        self.cuadro = 0
        self.ejecutado = set()
        self.leido = set()
        self.vigila = None
        self.bios_usadas = set()
        self._pc0 = 0
        self.filas = set()
        self.mando = 0xFF                     # sin nada pulsado en el puerto de mandos

    def _leer(self, d):
        d &= 0xFFFF
        if self.org <= d < self.fin and not (self._pc0 <= d < self._pc0 + 4):
            self.leido.add(d)
        return self.mem[d]

    def _bios(self):
        pc = self.pc
        self.bios_usadas.add(pc)
        if pc == 0x013B:                      # WSLREG: la pagina 2 ya tiene el cartucho
            self.pc = self._pop()
        elif pc == 0x013E:                    # RDVDP: el estado (bit 7 = fin de cuadro)
            self.a = 0x80
            self.pc = self._pop()
        elif pc == 0x0141:                    # SNSMAT: se apunta que filas se leen
            self.filas.add(self.a)
            super()._bios()
        elif pc == 0x0096 and self.a == 14:   # RDPSG 14: el mando del puerto 1, a nivel bajo
            self.a = self.mando
            self.pc = self._pop()
        elif pc == 0x0038:
            raise RuntimeError("0x0038")
        else:
            super()._bios()
            if pc in (0x0047, 0x0093):        # WRTVDP y WRTPSG acaban en `ei` en la BIOS del MSX
                self.iff = True

    def paso(self):
        pc = self.pc
        if pc < 0x4000:
            self._bios()
            return
        self._pc0 = pc
        op = self.mem[pc]
        if op == 0xF3:
            self.iff = False
        elif op == 0xFB:
            self.iff = True
        self.ejecutado.add(pc)
        if self.vigila:
            self.vigila(pc)
        bc = self.bc
        self._una()
        self.ciclos += ciclos(self.mem, pc, self.pc, bc, self.bc)

    def arranca(self):
        self.sp = 0xF380
        self._push(0x0000)
        self.pc = self.init

    def un_cuadro(self):
        while self.ciclos < CICLOS_CUADRO:
            self.paso()
        self.ciclos -= CICLOS_CUADRO
        self.cuadro += 1
        if self.iff and (self.vdp.regs[1] & 0x20):
            self.iff = False
            self._push(self.pc)
            self.pc = 0xFD9A

    def cuadros(self, n, cada=None):
        for _ in range(n):
            self.un_cuadro()
            if cada:
                cada(self)


def pulsa(g, teclas):
    """Teclas del teclado y del mando a la vez; lo que no se nombra queda suelto."""
    t = bytearray([0xFF] * 11)
    for k in teclas:
        if k in TECLA:
            f, b = TECLA[k]
            t[f] &= ~(1 << b) & 0xFF
    g.teclas[:] = t
    m = 0xFF
    for k in teclas:
        if k in MANDO:
            m &= ~(1 << MANDO[k]) & 0xFF
    g.mando = m


if __name__ == "__main__":
    import vdp
    g = Cartucho(sys.argv[1] if len(sys.argv) > 1 else None)
    g.arranca()
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 300
    g.cuadros(n)
    im = vdp.imagen(bytes(g.vdp.vram), bytes(g.vdp.regs), escala=2)
    out = sys.argv[3] if len(sys.argv) > 3 else "work/cuadro.png"
    im.save(out)
    print("cuadro", g.cuadro, "ejecutadas", len(g.ejecutado), "bios", sorted(hex(x) for x in g.bios_usadas))
