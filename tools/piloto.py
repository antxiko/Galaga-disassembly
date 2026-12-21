#!/usr/bin/env python3
"""Un jugador para las GIF: se pone debajo del enemigo que tiene mas cerca en x y dispara; se aparta de las
balas y de los que bajan cuando los tiene encima.

Solo mira lo que esta en la pantalla, en la RAM del cartucho:
  la nave        0xE7B4 (y), 0xE7B5 (x); fuera de la pantalla con y = 0xE0
  los enemigos   los sprites de 0xE780 (12 o 13, 4 bytes: y, x, dibujo, color) y la formacion (0xE300 + casilla
                 ocupada, la x en 0xE32D + casilla)
  las balas      0xE7C0 (8 sprites)
  la fase        0xE028 (0 jugando; 2 atrapada...); 0xE116 <> 0: la nave esta explotando (nave_perdida, 0x855D)

jugar() lleva la partida con este jugador y, si la nave cae, vuelve a una foto de unos segundos antes y prueba con
algo de azar: asi la GIF sale de una partida de verdad sin muertes que no se quieren.
"""
import copy
import random


def nave(m):
    return m[0xE7B4], m[0xE7B5]


def voladores(m):
    out = []
    for k in range(13):
        y, x = m[0xE780 + 4 * k], m[0xE781 + 4 * k]
        if y < 0xC0:
            out.append((y, x))
    return out


def formacion(m):
    return [m[0xE32D + c] for c in range(45) if m[0xE300 + c]]


def balas(m):
    return [(m[0xE7C0 + 4 * k], m[0xE7C1 + 4 * k]) for k in range(8) if m[0xE7C0 + 4 * k] < 0xC0]


class Piloto:
    def __init__(self, semilla=0):
        self.rnd = random.Random(semilla)
        self.t = 0

    def teclas(self, m):
        self.t += 1
        ny, nx = nave(m)
        if ny >= 0xC0:
            return []
        peligro = [(y, x) for y, x in balas(m) + voladores(m) if ny - 48 < y < ny + 8 and abs(x - nx) < 14]
        if peligro:
            y, x = min(peligro, key=lambda p: abs(p[1] - nx))
            lado = "izq" if x >= nx else "der"
            if nx < 24:
                lado = "der"
            if nx > 0xB0:
                lado = "izq"
            return [lado]
        objetivos = [x for y, x in voladores(m) if y < ny - 20] + formacion(m)
        out = []
        if objetivos:
            x = min(objetivos, key=lambda v: abs(v - nx) + self.rnd.random() * 6)
            if x > nx + 2:
                out.append("der")
            elif x < nx - 2:
                out.append("izq")
        if self.t % 6 < 3:
            out.append("espacio")
        return out


def jugar(g, cuadros, cada, piloto=None, sin_muertes=True, atras=180):
    """Juega `cuadros` cuadros llamando a cada(g) en cada uno; si la nave cae, vuelve atras y prueba otra cosa."""
    from cartucho_run import pulsa
    p = piloto or Piloto()
    fotos = []
    hecho = []
    n = 0
    intentos = 0
    while n < cuadros:
        if n % 60 == 0:
            fotos.append((n, copy.deepcopy(g), copy.deepcopy(p), len(hecho)))
            fotos = fotos[-8:]
        pulsa(g, p.teclas(g.mem))
        g.un_cuadro()
        hecho.append(cada(g))
        n += 1
        if sin_muertes and g.mem[0xE116] and intentos < 60:      # 0xE116: la explosion de la nave (0x855D)
            intentos += 1
            k = max(0, len(fotos) - 1 - atras // 60)
            n, g2, p2, h = fotos[k]
            g.__dict__.update(copy.deepcopy(g2).__dict__)
            p = copy.deepcopy(p2)
            p.rnd.seed(intentos * 7919)
            del hecho[h:]
            fotos = fotos[:k + 1]
    return hecho
