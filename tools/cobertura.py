#!/usr/bin/env python3
"""Cobertura dinamica: el cartucho ejecutado con un jugador al azar.

Apunta cada direccion ejecutada y, para las que el trazado estatico no conoce, de donde se llego
(la instruccion anterior). Sirve para encontrar los saltos indirectos que faltan en el .entries.

Uso: cobertura.py <semilla> <cuadros> <salida.json>
"""
import json
import os
import random
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from cartucho_run import Cartucho, pulsa  # noqa: E402


def main():
    semilla, n, salida = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
    rnd = random.Random(semilla)
    g = Cartucho()
    g.arranca()
    origen = {}
    prev = [0]

    def vigila(pc):
        if pc not in origen:
            origen[pc] = prev[0]
        prev[0] = pc
    g.vigila = vigila
    dirs = ["arriba", "abajo", "izq", "der"]
    d = "der"
    for c in range(n):
        if c % 1500 < 10 and c > 100:
            pulsa(g, ["espacio"])
        else:
            if c % rnd.choice((8, 16, 30)) == 0:
                d = rnd.choice(dirs)
            teclas = [d]
            if rnd.random() < 0.3:
                teclas.append("espacio")
            pulsa(g, teclas)
        g.un_cuadro()
    json.dump({"ejecutado": sorted(g.ejecutado), "origen": {str(k): v for k, v in origen.items()},
               "leido": sorted(g.leido)}, open(salida, "w"))
    print("semilla", semilla, "ejecutadas", len(g.ejecutado))


if __name__ == "__main__":
    main()
