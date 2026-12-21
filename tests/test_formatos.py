"""tools/formatos.py lee la ROM sin ejecutarla; aqui se coteja con el cartucho ejecutado (tools/cartucho_run.py)."""

import os
import sys
import unittest

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "tools"))
import formatos as F  # noqa: E402
from cartucho_run import Cartucho  # noqa: E402

_C = {}


def cartucho60():
    """El cartucho 60 cuadros despues de encender: graficos montados y el titulo en pantalla."""
    if "c" not in _C:
        c = Cartucho()
        c.arranca()
        c.cuadros(60)
        _C["c"] = c
    return _C["c"]


def llama(c, pc, a):
    """Ejecuta una rutina del cartucho con A = a sobre una copia de la RAM y la VRAM."""
    g = Cartucho()
    g.mem[:] = c.mem
    g.vdp.vram[:] = c.vdp.vram
    g.sp = 0xF300
    g._push(0x0000)
    g.a, g.pc, g.iff = a, pc, False
    n = 0
    while g.pc != 0x0000:
        g.paso()
        n += 1
        if n > 3000000:
            raise RuntimeError("no vuelve")
    return g


class Graficos(unittest.TestCase):
    def test_sprites_y_colores_iguales_que_el_cartucho(self):
        v = F.Graficos(F.Rom()).monta()
        e = cartucho60().vdp.vram
        self.assertEqual(bytes(v[0x3800:0x4000]), bytes(e[0x3800:0x4000]))
        self.assertEqual(bytes(v[0x2000:0x3800]), bytes(e[0x2000:0x3800]))

    def test_patrones_iguales_salvo_letras_del_titulo_y_estrellas(self):
        v = F.Graficos(F.Rom()).monta()
        e = cartucho60().vdp.vram
        distintos = [i for i in range(0x1800) if v[i] != e[i]]
        # 0x0500-0x067F: las letras grandes del titulo (letras_titulo, 0x9790);
        # los caracteres 0x20-0x27 de cada tercio: las estrellas, que cambian cada cuadro
        fuera = [i for i in distintos
                 if not (0x500 <= i < 0x680) and not (0x20 <= (i & 0x7FF) // 8 < 0x28)]
        self.assertEqual(fuera, [])
        self.assertGreater(sum(1 for x in v[0:0x1800] if x), 3000)

    def test_los_8_enemigos_de_los_desafios(self):
        c = cartucho60()
        r = F.Rom()
        for a in range(8):
            g = F.Graficos(r)
            g.monta()
            color = g.desafio(a)
            h = llama(c, 0x95C6, a)
            self.assertEqual(bytes(g.vram[0x3C00:0x3D00]), bytes(h.vdp.vram[0x3C00:0x3D00]), a)
            self.assertEqual(color, h.mem[0xE05C], a)


class Fases(unittest.TestCase):
    def test_cada_cuarta_es_desafio_y_despues_de_la_0x1a_la_0x17(self):
        f = F.fases(F.Rom(), 40)
        self.assertEqual([k for k, (t, _) in enumerate(f[:27]) if t == "desafio"], [2, 6, 10, 14, 18, 22, 26])
        # 0x1B fases y vuelta a la 0x17: la 27 es la 23 otra vez
        self.assertEqual(f[27], f[23])
        self.assertEqual(f[31], f[27])


if __name__ == "__main__":
    unittest.main()
