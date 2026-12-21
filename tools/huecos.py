#!/usr/bin/env python3
"""Cruza la cobertura dinamica (work/cob*.json) con el trazado estatico.

Lista las direcciones ejecutadas que el trazado da por datos, agrupadas por su primera direccion, con la
instruccion desde la que se llego: son los destinos de saltos indirectos que faltan en el .entries.
"""
import glob
import json
import os
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
t = json.load(open(os.path.join(RAIZ, "work", "galaga.trace.json")))
codigo = set()
for k, a, b in t["blocks"]:
    if k == "c":
        codigo.update(range(a, b))
ej = set()
origen = {}
for f in glob.glob(os.path.join(RAIZ, "work", "cob*.json")):
    j = json.load(open(f))
    ej.update(j["ejecutado"])
    for k, v in j["origen"].items():
        origen.setdefault(int(k), v)
fuera = sorted(x for x in ej if x not in codigo)
print("ejecutadas %d, fuera del trazado %d" % (len(ej), len(fuera)))
ant = None
for x in fuera:
    o = origen.get(x, 0)
    if o not in fuera or (ant is not None and x - ant > 4):
        print("  %04X  <- %04X" % (x, o))
    ant = x
if len(sys.argv) > 1:
    nunca = sorted(x for x in codigo if x not in ej)
    print("del trazado sin ejecutar:", len(nunca))
