#!/usr/bin/env python3
"""Cada comentario (C) y cada etiqueta (L) de las notas tiene que caer en el principio de una instruccion del
listado: si no, mkasm lo pierde sin avisar.  Uso: check_notas.py src/JUEGO.notes src/JUEGO.asm"""
import re
import sys

ins = set()
for ln in open(sys.argv[2], encoding="utf-8"):
    m = re.match(r"^\t[^;]*;([0-9a-f]{4})\b", ln)
    if m:
        ins.add(int(m.group(1), 16))
malas = []
for n, ln in enumerate(open(sys.argv[1], encoding="utf-8"), 1):
    p = ln.split(None, 2)
    if len(p) >= 2 and p[0] in ("C", "L"):
        a = int(p[1], 0)
        if a not in ins:
            malas.append((n, p[0], hex(a)))
for m in malas:
    print("linea %d: %s %s no es el principio de una instruccion" % m)
print("%d fuera de sitio" % len(malas))
sys.exit(1 if malas else 0)
