# Vuelca la VRAM de openMSX con el titulo pintado (6 s despues de encender), sin ventana.
set renderer none
set throttle off
after time 6 {
    set f [open [file normalize work/omsx_titulo.vram] wb]; puts -nonewline $f [debug read_block VRAM 0 16384]; close $f
    set f [open [file normalize work/omsx_titulo.regs] wb]; puts -nonewline $f [binary format c8 [list [vdpreg 0] [vdpreg 1] [vdpreg 2] [vdpreg 3] [vdpreg 4] [vdpreg 5] [vdpreg 6] [vdpreg 7]]]; close $f
    exit
}
