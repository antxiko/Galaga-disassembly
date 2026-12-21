"""La web, comprobada contra el listado: las cifras de la portada y de Por dentro, y el barrido de
nombres de otros juegos de la serie."""

import os
import re
import subprocess
import sys
import unittest

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "tools"))

TAM = 16384          # el chip: 16 KB (se vuelca en 32 KB, cada mitad dos veces)
DOCS = os.path.join(RAIZ, "docs")
ASM = {"ga": os.path.join(RAIZ, "src", "galaga.asm")}
FILA = re.compile(r"^\s+def(b|w)\s+([^;]+?)\s*;\s*([0-9a-f]{4})")

OTROS_JUEGOS = (
    "Tennis", "Pitfall", "Temptations", "Stardust", "Ale Hop", "Colt 36",
    "Antarctic", "Athletic Land", "Monkey Academy", "F-1 Spirit", "Pippols",
    "Time Pilot", "Frogger", "Super Cobra", "Billiards", "Mahjong",
    "Hyper Rally", "Nemesis", "Demonia", "Cabbage", "Hole in One",
    "Casio World Open", "3D Golf", "Konami's Baseball", "Yie Ar Kung-Fu",
    "King's Valley", "Sky Jaguar", "Mopi Ranger", "Descubrimiento",
    "War in Middle Earth", "Ping Pong", "Soccer", "Football", "Road Fighter",
    "Hyper Sports", "Hyper Olympic", "Goonies", "Knightmare", "Twin Bee",
    "Penguin", "Bomber", "Circus Charlie", "Comic Bakery", "Magical Tree",
    "King Kong", "Vampire Killer", "Q*bert", "Qbert", "Quarth", "Metal Gear",
    "Space Manbow", "Salamander", "Parodius", "Contra", "Usas", "Galious",
    "Goemon", "Hinotori", "Shalom", "Rastan", "Dunk Shot", "Pennant",
    "Game Master", "Synthesizer", "Majutsushi", "Sparkie", "Juno First",
    "Crazy Train", "Pooyan", "Ski Command", "Exciting Baseball", "Exciting Jockey",
    "Pachinko", "Car Fighter", "Ice World", "Shindobaddo", "Sindbad", "Simbad",
    "Eagle Fighter", "Exoide", "Iga Ninpouchou", "Ninpouchou", "Mangetsu", "Koneko", "Moai", "Kenja", "Stone of Wisdom", "Seal of Hades", "Hadesu",
    "Alcazar", "Activision", "Lupin", "Cagliostro", "Babylon", "Malaya", "Higemaru", "Golvellius", "Snatcher",
    "Elevator", "Uranai", "Treasure", "Pony Canyon",
    "Bosconian", "Barunba", "Pac-Man", "Pacman", "Zukkoke", "Yajikita", "Ninja Kun", "Ashura", "Koronis", "Rambo",
    "Psycho World", "Kid Wiz", "Gorby", "Puyo", "Eggerland", "Vaxol", "Choro Q", "Trueno", "Crusader",
    "Tetris", "Mutan Zone", "Nuclear Bowls", "Nyancle", "Quinpl", "Uranai",
    "Dig Dug", "DigDug", "Pooka", "Fygar",
)


def lee_texto(ruta):
    with open(ruta, encoding="utf-8") as f:
        return f.read()


def bytes_de_datos(v):
    """Cuantos bytes salen en filas defb/defw del listado: los DATOS."""
    n = 0
    for ln in lee_texto(ASM[v]).splitlines():
        m = FILA.match(ln)
        if m:
            toks = [t for t in m.group(2).split(",") if t.strip()]
            n += len(toks) * (1 if m.group(1) == "b" else 2)
    return n


def densidad(v):
    return subprocess.run([sys.executable, os.path.join(RAIZ, "tools", "densidad.py"), ASM[v]],
                          capture_output=True, text=True, check=True).stdout


class LasCifras(unittest.TestCase):
    def setUp(self):
        import contenido_web
        self.w = contenido_web

    def test_la_suma_de_bytes_da_el_chip(self):
        self.assertEqual(self.w.CODIGO + self.w.DATOS, TAM)

    def test_los_datos_de_la_portada_son_los_del_listado(self):
        self.assertEqual(self.w.DATOS, bytes_de_datos("ga"))

    def test_la_densidad_de_la_portada_es_la_del_listado(self):
        s = densidad("ga")
        m = re.search(r"(\d+) instrucciones, (\d+) comentarios", s)
        self.assertEqual((self.w.INSTRUCCIONES, self.w.COMENTARIOS), (int(m.group(1)), int(m.group(2))))
        m = re.search(r"por debajo del 10 %, de (\d+)", s)
        self.assertEqual(self.w.RUTINAS, int(m.group(1)))

    def test_por_dentro_dice_las_cifras(self):
        es = lee_texto(os.path.join(DOCS, "es", "POR-DENTRO.md"))
        en = lee_texto(os.path.join(DOCS, "UNDER-THE-HOOD.md"))
        mil = lambda n, s: f"{n:,}".replace(",", s)   # noqa: E731
        for v in ASM:
            datos = bytes_de_datos(v)
            m = re.search(r"(\d+) instrucciones, (\d+) comentarios, ([\d.]+) %", densidad(v))
            ins, com, pct = int(m.group(1)), int(m.group(2)), m.group(3)
            for n in (TAM - datos, datos, ins, com):
                self.assertIn(mil(n, "."), es, (v, n))
                self.assertIn(mil(n, ","), en, (v, n))
            self.assertIn(pct.replace(".", ",") + " %", es, v)
            self.assertIn(pct + "%", en, v)

    def test_la_ficha_dice_el_volcado(self):
        for idioma in ("es", "en"):
            ficha = " ".join(self.w.PORTADA[idioma]["ficha"])
            self.assertIn(self.w.SHA1[:8], ficha)


class SinNombresDeOtroJuego(unittest.TestCase):
    def _revisa(self, ruta):
        texto = lee_texto(ruta)
        for juego in OTROS_JUEGOS:
            self.assertNotIn(juego, texto, "%s nombra a %s" % (ruta, juego))

    def test_el_encabezado_de_los_listados(self):
        for v in ASM:
            cabeza = "\n".join(lee_texto(ASM[v]).splitlines()[:30])
            self.assertIn("Galaga", cabeza)
            for juego in OTROS_JUEGOS:
                self.assertNotIn(juego, cabeza)

    def test_la_licencia_los_avisos_y_los_readme(self):
        for fn in ("LICENSE", "README.md", "README.es.md", "AVISO-LEGAL.md", "LEGAL-NOTICE.md", ".recomp.json"):
            self._revisa(os.path.join(RAIZ, fn))
            self.assertIn("Galaga", lee_texto(os.path.join(RAIZ, fn)), fn)

    def test_las_herramientas_no_apuntan_a_otra_rom(self):
        for fn in os.listdir(os.path.join(RAIZ, "tools")):
            if fn.endswith((".py", ".sh", ".tcl")):
                texto = lee_texto(os.path.join(RAIZ, "tools", fn)).lower()
                for rom in re.findall(r"['\"/ ](?!self\.)(\w+)\.rom\b(?!\()", texto):     # F.Rom(v) es la clase de formatos.py
                    self.assertIn(rom, ("galaga", "x", "g"), "%s: %s.rom" % (fn, rom))

    def test_la_web_no_nombra_otro_juego(self):
        for raiz, _, ficheros in os.walk(DOCS):
            if "_site" in raiz:
                continue
            for fn in ficheros:
                if fn.endswith((".md", ".html")):
                    self._revisa(os.path.join(raiz, fn))


IMG = re.compile(r"!\[[^\]]*\]\(([^)]+)\)|src=\"([^\"]+)\"")


def recursos(ruta):
    return {(a or b).split("/")[-1] for a, b in IMG.findall(lee_texto(ruta))
            if (a or b).endswith((".png", ".gif"))}


PARES = [("THE-GAME.md", "LA-PARTIDA.md"), ("THE-ENEMIES.md", "LOS-ENEMIGOS.md"),
         ("THE-SPRITES.md", "LOS-DIBUJOS.md"), ("THE-TEXTS.md", "LOS-TEXTOS.md"),
         ("THE-SOUND.md", "EL-SONIDO.md"), ("CURIOSITIES.md", "CURIOSIDADES.md"),
         ("SECRETS-AND-BUGS.md", "SECRETOS-Y-FALLOS.md"), ("UNDER-THE-HOOD.md", "POR-DENTRO.md")]


def enlazadas(ruta):
    """Las imagenes enlazadas (las de pinchar para verlas a tamano real)."""
    return {b.split("/")[-1] for _, b in re.findall(r"\]\((\.\./)?imagenes/([^)]+)\)", lee_texto(ruta))}


class LasImagenesYElSonido(unittest.TestCase):
    def test_estan_todas_las_imagenes_que_se_nombran(self):
        for en, es in PARES:
            for ruta in (os.path.join(DOCS, en), os.path.join(DOCS, "es", es)):
                for img in recursos(ruta) | enlazadas(ruta):
                    self.assertTrue(os.path.exists(os.path.join(DOCS, "imagenes", img)), "%s: %s" % (ruta, img))

    def test_los_dos_idiomas_tienen_las_mismas_imagenes(self):
        for en, es in PARES:
            self.assertEqual(recursos(os.path.join(DOCS, en)), recursos(os.path.join(DOCS, "es", es)), en)

    def test_los_mp3_estan_y_se_nombran_en_los_dos_idiomas(self):
        mp3 = sorted(f for f in os.listdir(os.path.join(DOCS, "audio")) if f.endswith(".mp3"))
        self.assertEqual(len(mp3), 20)
        for f in mp3:
            self.assertGreater(os.path.getsize(os.path.join(DOCS, "audio", f)), 1000, f)
            for p in (os.path.join(DOCS, "THE-SOUND.md"), os.path.join(DOCS, "es", "EL-SONIDO.md")):
                self.assertIn(f, lee_texto(p), (p, f))


ETIQUETA = re.compile(r"`([a-z][a-z0-9_]*)`,? \(?(0x[0-9A-F]{4})")


def etiquetas():
    """nombre -> direccion de cada etiqueta del listado (la de la primera instruccion de debajo)."""
    filas = lee_texto(ASM["ga"]).splitlines()
    out = {}
    for i, fila in enumerate(filas):
        m = re.match(r"^([a-z][a-z0-9_]*):", fila)
        if m:
            for sig in filas[i + 1:i + 6]:
                d = re.search(r";([0-9a-f]{4})\b", sig)
                if d and not sig.startswith(";"):
                    out[m.group(1)] = int(d.group(1), 16)
                    break
    return out


class LasDirecciones(unittest.TestCase):
    def test_cada_rutina_nombrada_esta_donde_dice_la_web(self):
        et = etiquetas()
        vistas = 0
        for raiz, _, ficheros in os.walk(DOCS):
            for fn in ficheros:
                if fn.endswith(".md"):
                    for nombre, dire in ETIQUETA.findall(lee_texto(os.path.join(raiz, fn))):
                        if nombre in et:
                            vistas += 1
                            self.assertEqual(et[nombre], int(dire, 16), "%s: %s %s" % (fn, nombre, dire))
        self.assertGreater(vistas, 80)


if __name__ == "__main__":
    unittest.main()
