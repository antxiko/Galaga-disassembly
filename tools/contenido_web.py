#!/usr/bin/env python3
"""EL CONTENIDO de la web de este cartucho: lo unico que es de este juego.

jekyll.py y make_web.py son la maquinaria y no llevan dentro el nombre de
ningun juego: lo leen de aqui.

Las cifras estan medidas con las herramientas de tools/: CODIGO y DATOS los imprime tools/presupuesto.py
(make sanity), sobre los 16 KB del chip; INSTRUCCIONES, COMENTARIOS y RUTINAS los da tools/densidad.py
(make densidad: "de N" rutinas, "N instrucciones, M comentarios").
"""

NOMBRE = "Galaga"
EDITOR = "Namcot"
ANIO = 1984
REPOSITORIO = "https://github.com/antxiko/Galaga-disassembly"
SHA1 = "faa5aef23febc61a875e28eebe3aadf83e1f5ba7"          # galaga.rom

CODIGO = 10239
DATOS = 6145
RUTINAS = 666
INSTRUCCIONES = 5800
COMENTARIOS = 4508


def densidad(idioma):
    """El porcentaje comentado, con la coma o el punto de cada idioma."""
    d = "%.1f" % (100.0 * COMENTARIOS / INSTRUCCIONES)
    return d.replace(".", ",") if idioma == "es" else d


PIE_LEGAL = {
    "es": "<em>Galaga</em> es una recreativa de Namco de 1981; esta versi&oacute;n para MSX la public&oacute; Namcot "
          "en 1984 en un cartucho de 16 KB. Todos los derechos sobre el juego siguen siendo de sus titulares. Este "
          "trabajo es de preservaci&oacute;n, estudio y documentaci&oacute;n, y la imagen de la ROM no se distribuye.",
    "en": "<em>Galaga</em> is a 1981 Namco arcade game; this MSX version was published by Namcot in 1984 on a 16 KB "
          "cartridge. All rights in the game remain with their holders. This is preservation, study and "
          "documentation work, and the ROM image is not distributed.",
}

PORTADA = {
    "es": dict(
        titulo="Galaga - desensamblado comentado",
        claim="Cuarenta enemigos en formaci&oacute;n, jefes que atrapan tu nave con un rayo y fases de desaf&iacute;o "
              "cada cuatro. El cartucho entero, desmontado y comentado: once tareas que se turnan dentro de la "
              "interrupci&oacute;n, rutas de vuelo escritas como peque&ntilde;os programas, un motor de sonido de 41 "
              "voces y el enemigo que se parte en tres. Todas las im&aacute;genes salen de leer la ROM o de ejecutarla.",
        ficha=["Namcot - <b>(c) 1984</b> (recreativa de Namco, 1981)",
               "Cartucho de <b>16 KB</b>", "<b>MSX</b>", "Volcado <b>faa5aef2...</b>"],
        aviso="<b>Aqu&iacute; no hay capturas.</b> Cada imagen sale de <b>leer la ROM</b> o de <b>ejecutarla</b> en un "
              "Z80 escrito en Python; los gr&aacute;ficos y el sonido le&iacute;dos de la ROM, cotejados con el "
              "cartucho en marcha.",
    ),
    "en": dict(
        titulo="Galaga - commented disassembly",
        claim="Forty enemies in formation, bosses that catch your ship with a beam and a challenging stage every "
              "fourth. The whole cartridge, taken apart and commented: eleven tasks taking turns inside the "
              "interrupt, flight paths written as little programs, a 41-voice sound engine and the enemy that "
              "splits in three. Every picture comes from reading the ROM or running it.",
        ficha=["Namcot - <b>(c) 1984</b> (Namco arcade, 1981)",
               "<b>16 KB</b> cartridge", "<b>MSX</b>", "Dump <b>faa5aef2...</b>"],
        aviso="<b>There are no screenshots here.</b> Every picture comes from <b>reading the ROM</b> or <b>running it</b> "
              "on a Z80 written in Python; the graphics and the sound read from the ROM, checked against the running "
              "cartridge.",
    ),
}

PAGINAS = [
    [("THE-GAME.html", "LA-PARTIDA.html", "The game", "La partida",
      "the controls, a game played by the cartridge, the stages, the score and the extra ships",
      "los mandos, una partida jugada por el cartucho, las fases, los puntos y las naves de m&aacute;s"),
     ("THE-ENEMIES.html", "LOS-ENEMIGOS.html", "The enemies", "Los enemigos",
      "the formation, the flight paths, the tractor beam, the transformation and the challenging stages",
      "la formaci&oacute;n, las rutas de vuelo, el rayo tractor, la transformaci&oacute;n y los desaf&iacute;os"),
     ("THE-SPRITES.html", "LOS-DIBUJOS.html", "The sprites", "Los dibujos",
      "every enemy in its eight postures, the challenge enemies and how a script builds the graphics",
      "cada enemigo en sus ocho posturas, los de los desaf&iacute;os y c&oacute;mo un guion monta los gr&aacute;ficos"),
     ("THE-TEXTS.html", "LOS-TEXTOS.html", "The texts", "Los textos",
      "every text in the ROM and the big letters of the title", "todos los textos de la ROM y las letras grandes del t&iacute;tulo"),
     ("THE-SOUND.html", "EL-SONIDO.html", "The sound", "El sonido",
      "the twenty sounds, in MP3, and the 41-voice engine", "los veinte sonidos, en MP3, y el motor de 41 voces")],
    [("CURIOSITIES.html", "CURIOSIDADES.html", "Curiosities", "Curiosidades",
      "a starfield made twice, a formation that is not made of sprites, a chip seen twice",
      "un fondo de estrellas hecho dos veces, una formaci&oacute;n que no son sprites, un chip que se ve dos veces"),
     ("SECRETS-AND-BUGS.html", "SECRETOS-Y-FALLOS.html", "Secrets and bugs", "Secretos y fallos",
      "the programmer's signature, a GREAT nobody sees, code nobody names",
      "la firma del programador, un GREAT que no ve nadie, c&oacute;digo que nadie nombra")],
    [("UNDER-THE-HOOD.html", "POR-DENTRO.html", "Under the hood", "Por dentro",
      "rebuilding the ROM, the interrupt and the eleven tasks, the RAM and the tools",
      "rehacer la ROM, la interrupci&oacute;n y las once tareas, la RAM y las herramientas")],
]

# Repositorio nuevo: no hay paginas viejas que redirigir.
VIEJAS = {}

LOGOTIPO = "titulo.png"
