"""Lo que se afirma del cartucho, comprobado contra sus bytes.

Con la ROM delante se lee ella; sin ella (un clon del repositorio), el binario que sale de reensamblar
el listado (`make verify` lo deja en work/galaga.bin, igual que la ROM byte a byte).
"""

import os
import re
import unittest

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROM = os.path.join(RAIZ, "galaga.rom")
BIN = os.path.join(RAIZ, "work", "galaga.bin")
ASM = os.path.join(RAIZ, "src", "galaga.asm")


def lee():
    with open(ROM if os.path.exists(ROM) else BIN, "rb") as f:
        return f.read()


def m(a, n=1):
    """Bytes tal como los ve el MSX en a (0x4000-0xBFFF): la ROM de 32 KB va seguida."""
    return lee()[a - 0x4000:a - 0x4000 + n]


def w(a):
    b = m(a, 2)
    return b[0] | b[1] << 8


def instrucciones():
    out = {}
    with open(ASM, encoding="utf-8") as f:
        for ln in f.read().splitlines():
            g = re.match(r"^\t(\S.*?)\s*;([0-9a-f]{4})", ln)
            if g and not g.group(1).startswith("def"):
                out[int(g.group(2), 16)] = re.sub(r"\s+", " ", g.group(1)).strip()
    return out


class Cartucho(unittest.TestCase):
    def test_cabecera_y_nombre(self):
        self.assertEqual(m(0x4000, 4), bytes([0x41, 0x42, 0x17, 0x40]))   # AB, INIT 0x4017
        self.assertEqual(m(0x4011, 7), b"GALAGA!")

    def test_un_chip_de_16_kb_visto_dos_veces(self):
        r = lee()
        self.assertEqual(len(r), 0x8000)
        self.assertEqual(r[0x0000:0x2000], r[0x2000:0x4000])   # 0x4000 = 0x6000
        self.assertEqual(r[0x4000:0x6000], r[0x6000:0x8000])   # 0x8000 = 0xA000
        self.assertNotEqual(r[0x0000:0x2000], r[0x4000:0x6000])

    def test_registros_del_vdp(self):
        # partida: SCREEN 2, nombres 0x1800, colores 0x2000, patrones 0x0000, SAT 0x1B00, sprites 0x3800
        self.assertEqual(m(0x8AB2, 8), bytes([0x02, 0x82, 0x06, 0xFF, 0x03, 0x36, 0x07, 0x00]))
        # titulo: SCREEN 1, colores 0x1C00
        self.assertEqual(m(0x8ABA, 8), bytes([0x00, 0x82, 0x06, 0x70, 0x00, 0x36, 0x07, 0x00]))

    def test_once_tareas_desde_0x4197(self):
        dirs = [w(0x4197 + 2 * i) for i in range(11)]
        self.assertEqual(dirs, [0x41D7, 0x4635, 0x4D04, 0x8003, 0x875A, 0x534E, 0x570B, 0x48E3, 0x8193,
                                0x5E5E, 0x5848])


class Partida(unittest.TestCase):
    def test_pasada_la_fase_0x1a_vuelve_a_la_0x17(self):
        ins = instrucciones()
        self.assertEqual(ins[0x5B24], "cp 01bh")
        self.assertEqual(ins[0x5B28], "ld a,017h")

    def test_cada_cuarta_fase_es_de_desafio(self):
        ins = instrucciones()
        self.assertEqual(ins[0x5B2E], "and 003h")
        self.assertEqual(ins[0x5B30], "jp z,fase_desafio")

    def test_naves_extra_30000_y_cada_70000(self):
        ins = instrucciones()
        self.assertEqual(ins[0x5A31], "ld a,003h")
        self.assertEqual(ins[0x5A33], "ld (0e047h),a")
        self.assertEqual(ins[0x5A36], "ld a,007h")
        self.assertEqual(ins[0x5A38], "ld (0e048h),a")

    def test_las_balas_de_cada_enemigo_van_en_su_mas_11(self):
        ins = instrucciones()
        self.assertEqual(ins[0x4AE0], "ld a,(0e093h)")
        self.assertEqual(ins[0x58AF], "add a,006h")
        self.assertEqual(ins[0x58B3], "dec a")
        # 1-4 balas por fase (0x5F73)
        self.assertTrue(all(1 <= b <= 4 for b in m(0x5F73, 32)))

    def test_comprobacion_que_siempre_pasa(self):
        ins = instrucciones()
        self.assertEqual(ins[0x58A9], "sub a")
        self.assertEqual(ins[0x58AA], "cp 00bh")


class SinUso(unittest.TestCase):
    def test_firma_en_la_fila_de_velocidad_0(self):
        self.assertEqual(m(0x9F96, 10), b"BY FUKASHI")
        ins = instrucciones()
        self.assertEqual(ins[0x4F3C], "jr z,L_4F9A")        # velocidad 0: no se mueve
        self.assertEqual(ins[0x4F42], "ld de,09f80h")       # la fila 0 nunca se calcula

    def test_trozo_que_nadie_nombra(self):
        # ld a,(0xE018) / and a / jp nz,0x4DEF / inc de / inc de / jp 0x4DE2
        self.assertEqual(m(0x4F06, 12), bytes.fromhex("3a18e0a7c2ef4d1313c3e24d"))
        with open(ASM, encoding="utf-8") as f:
            txt = f.read().lower()
        self.assertNotIn("04f06h", txt)


class Fallos(unittest.TestCase):
    def test_great_cae_en_los_colores(self):
        # bcd_pinta: despues de cifras HL ya es una direccion de nombres (0x185F o 0x18BF) y se le suma 0x181A
        ins = instrucciones()
        self.assertEqual(ins[0x8667], "ld de,0181ah")
        self.assertEqual(ins[0x866A], "add hl,de")
        self.assertEqual(m(0x8675, 6), b" GREAT")
        for hl in (0x1859, 0x18B9):
            self.assertTrue(0x2000 <= hl + 6 + 0x181A < 0x3800)       # la tabla de colores


class Tareas(unittest.TestCase):
    def test_cada_pasa_a_nombra_su_tarea(self):
        # el bloque de la tarea k esta en 0xE500 + 0x20 k (crea_tareas, 0x417D): "la tarea N" tiene que ser esa
        import re
        with open(ASM, encoding="utf-8") as f:
            filas = f.read().splitlines()
        vistos = 0
        for i, fila in enumerate(filas[:-1]):
            mm = re.search(r"ld de,0(e[56][0-9a-f]0)h\s*;[0-9a-f]{4}\s*;(.*)", fila)
            if mm and "pasa_a" in filas[i + 1]:
                k = (int(mm.group(1), 16) - 0xE500) // 0x20
                n = re.search(r"tarea (\d+)", mm.group(2))
                if n:
                    vistos += 1
                    self.assertEqual(int(n.group(1)), k, fila)
        self.assertGreater(vistos, 20)


class Listado(unittest.TestCase):
    def test_comentado_al_menos_al_45(self):
        n = c = 0
        with open(ASM, encoding="utf-8") as f:
            for ln in f.read().splitlines():
                g = re.match(r"^\t(\S+).*;([0-9a-f]{4})(.*)$", ln)
                if g and not g.group(1).startswith("def"):
                    n += 1
                    c += ";" in g.group(3)
        self.assertGreaterEqual(c / n, 0.45)


if __name__ == "__main__":
    unittest.main()
