# Galaga (Namcot, 1984) - desensamblado
#
# El volcado tiene 32 KB, pero es un chip de 16 KB que el cartucho no decodifica
# en la A13: cada mitad de 8 KB se ve dos veces (0x4000 = 0x6000, 0x8000 = 0xA000).
#
# El orden: trazar el flujo -> generar el listado -> comprobar que vuelve a dar
# la ROM byte a byte -> las comprobaciones que el reensamblado NO cubre.
# La ROM no se distribuye: hace falta en la raiz como galaga.rom, y
# `make comprueba` verifica su sha256.

JUEGO  = galaga
ROM    = $(JUEGO).rom
SHA    = 9f488855344da4e8c320817879b92e32a5cf5d566a4c17354294d79026ba32ad
SRC    = src
WORK   = work
W      = $(WORK)
ORG    = 0x4000
TAM    = 0x8000
ESPEJO = 1
TITULO = Galaga - ROM de 16 KB (cada mitad de 8 KB se ve dos veces)
export JUEGO TAM ESPEJO W

all: listado verify sanity

$(ROM):
	@echo "=================================================================="
	@echo " Falta $(ROM), y este repositorio NO lo distribuye."
	@echo " Es Galaga (Namcot, 1984) para MSX, 32768 bytes."
	@echo " Ponlo aqui con ese nombre. Para comprobar que es el mismo:"
	@echo "     shasum -a 256 $(ROM)"
	@echo "     $(SHA)"
	@echo "=================================================================="
	@false

comprueba: $(ROM)
	@echo "$(SHA)  $(ROM)" | shasum -a 256 -c -

# El trazado sigue el flujo desde los puntos de entrada. Los que no se pueden
# deducir estaticamente -destinos de saltos indirectos- estan declarados en el
# .entries, cada uno con su justificacion.
$(W)/$(JUEGO).trace.json: $(ROM) $(SRC)/$(JUEGO).entries $(SRC)/$(JUEGO).nocode
	@mkdir -p $(W)
	python3 tools/z80trace.py $(ROM) $(ORG) $(SRC)/$(JUEGO).entries \
	        $(W)/$(JUEGO) $(SRC)/$(JUEGO).nocode

trace: $(W)/$(JUEGO).trace.json

listado: $(W)/$(JUEGO).trace.json $(SRC)/$(JUEGO).notes
	python3 tools/mkasm.py $(ROM) $(ORG) $(W)/$(JUEGO).trace.json \
	        $(SRC)/$(JUEGO).notes $(WORK)/msx.sym $(SRC)/$(JUEGO).asm "$(TITULO)"

# La prueba que decide si el desensamblado es fiable: el listado da la ROM.
verify: $(SRC)/$(JUEGO).asm $(ROM)
	@sh tools/verify_build.sh $(SRC)/$(JUEGO).asm $(ROM) $(ORG) espejo $(W)

# Lo que el reensamblado NO puede cazar: que unos datos se esten leyendo como
# codigo. El binario sale identico igual, porque los bytes no cambian.
sanity: $(W)/$(JUEGO).trace.json
	@echo "=================================================================="
	@echo " ningun byte declarado como datos puede salir como codigo"
	@echo "=================================================================="
	@python3 tools/check_trace.py $(W)/$(JUEGO).trace.json $(SRC)/$(JUEGO).nocode
	@python3 tools/check_datos_como_codigo.py $(W) $(SRC)
	@echo "=================================================================="
	@echo " ningun punto de entrada puede caer dentro de una zona de datos"
	@echo "=================================================================="
	@python3 tools/check_entradas.py $(SRC)/$(JUEGO).entries $(SRC)/$(JUEGO).notes \
	        $(SRC)/$(JUEGO).nocode
	@python3 tools/check_notas.py $(SRC)/$(JUEGO).notes $(SRC)/$(JUEGO).asm
	@echo "=================================================================="
	@echo " ni un byte del cartucho sin asignar"
	@echo "=================================================================="
	@python3 tools/presupuesto.py $(W) $(SRC)

densidad:
	@python3 tools/densidad.py $(SRC)/$(JUEGO).asm

test:
	@echo "=================================================================="
	@echo " Tests"
	@echo "=================================================================="
	@python3 -m unittest discover -s tests -v

clean:
	rm -f $(W)/$(JUEGO).trace.json $(W)/$(JUEGO).blocks

.PHONY: all comprueba trace listado verify sanity densidad test clean

# ---------------------------------------------------------------------------
# Lo que sale de leer y ejecutar la ROM, y la web
# ---------------------------------------------------------------------------
# Necesitan PIL, numpy y lameenc: el python de Programs.
PYIMG ?= /c/Users/Antxiko/AppData/Local/Programs/Python/Python313/python.exe
imagenes:
	$(PYIMG) tools/imagenes.py docs/imagenes

musica:
	$(PYIMG) tools/sonidos.py docs/audio

JEKYLL ?= C:/msys64/mingw64/bin/ruby C:/msys64/mingw64/bin/jekyll
web:
	python3 tools/jekyll.py docs
	python3 tools/make_web.py docs/imagenes docs/index.html en
	python3 tools/make_web.py docs/imagenes docs/es/index.html es
	rm -rf $(WORK)/_site
	$(JEKYLL) build -s docs -d $(WORK)/_site
	python3 tools/check_enlaces.py $(WORK)/_site

.PHONY: imagenes musica web
