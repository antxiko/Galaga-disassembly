# Sonda de openMSX (sin ventana) para cotejar las musicas: en el titulo, en cuadros fijos del juego (entradas
# en 0x40C8, justo despues de mandar los 13 registros al PSG), se piden las pistas de cada musica como las pide
# el juego (un 1 en 0xE200 + 8 x pista) y se apuntan los registros 0-13 del PSG en cada cuadro.
# Lo mismo hace tools/coteja_psg.py en nuestro emulador; work/omsx_psg.txt: "cuadro r0 r1 ... r13".
set renderer none
set throttle off
set ::n 0
set ::activo 0
set ::out [open [file normalize work/omsx_psg.txt] w]
# cuadro del juego -> pistas que se piden en el
set ::pide [dict create 60 {2 3 4} 520 {5 6 7} 640 {8 9 10} 970 {0 1}]
proc cuadro {} {
    if {!$::activo} return
    incr ::n
    if {[dict exists $::pide $::n]} {
        foreach p [dict get $::pide $::n] { debug write memory [expr {0xE200 + 8 * $p}] 1 }
    }
    set l $::n
    for {set r 0} {$r < 14} {incr r} { lappend l [debug read "PSG regs" $r] }
    puts $::out $l
    if {$::n >= 1060} { close $::out; exit }
}
debug set_bp 0x40C8 {} cuadro
after time 4 { set ::activo 1 }
