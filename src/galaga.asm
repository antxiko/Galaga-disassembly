; ==========================================================================
; Galaga - ROM de 16 KB (cada mitad de 8 KB se ve dos veces)
; ==========================================================================
; Generado por tools/mkasm.py a partir del trazado de flujo real.
; Los comentarios provienen de tools/../src/*.notes y estan anclados a
; direccion, de modo que sobreviven a un retrazado.
; ==========================================================================

	org 0x04000


; ----------------------------------------------------------------------
; DATOS cabecera: Cabecera del cartucho: AB, INIT 0x4017, y el nombre
;   "GALAGA!" tras 0x4010
;   0x4000..0x4017  (23 bytes)
DATA_cabecera:
	defb 041h,042h,017h,040h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h	; 4000  AB.@............
	defb 007h,047h,041h,04ch,041h,047h,041h	; 4010

; ======================================================================
; CODIGO 0x4017..0x4197  (384 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== ARRANQUE =====
; ----------------------------------------------------------------------
arranque:		; INIT: limpia la RAM, abre el cartucho tambien en la pagina 2, pone el VDP y los graficos, crea las 11 tareas y deja la interrupcion en H.KEYI
	ld hl,0e000h		;4017   ; 0xE000-0xEFFE a cero: toda la RAM del juego
	ld de,0e001h		;401a   ; DE = el siguiente
	ld bc,00ffeh		;401d   ; 4094 bytes
	ld (hl),000h		;4020   ; el primero a 0...
	ldir		;4022   ; ...y se arrastra por toda la RAM
	ld sp,0e700h		;4024   ; la pila bajo las dos copias de la tabla de sprites (0xE700/0xE780)
	call 00138h		;4027   ; BIOS RSLREG - Reads the primary slot register | RSLREG: la ranura de cada pagina
	and 0cfh		;402a   ; se borra la de la pagina 2 (bits 4-5)...
	ld c,a			;402c   ; C = sin la pagina 2
	and 00ch		;402d   ; ...y se pone la de la pagina 1 (bits 2-3) corrida dos bits: la pagina 2 = el cartucho
	add a,a			;402f   ; dos bits a la izquierda: de la pagina 1 a la 2
	add a,a			;4030
	or c			;4031   ; junto con las demas
	call 0013bh		;4032   ; BIOS WSLREG - Writes value to the primary slot register | WSLREG: 0x8000-0xBFFF = la otra mitad del cartucho
	call prepara		;4035   ; VDP, graficos, estrellas, sonido y las 11 tareas
	ld a,0c3h		;4038   ; H.KEYI = jp 0x404C: la interrupcion del VDP entra en el bucle del cuadro
	ld hl,cuadro		;403a   ; HL = 0x404C
	ld (0fd9ah),a		;403d   ; H.KEYI = jp...
	ld (0fd9bh),hl		;4040   ; ...0x404C
	ei			;4043   ; interrupciones abiertas
espera_cuadro:		; R1 = 0xE2: pantalla encendida con la interrupcion; y a esperar parados
	ld bc,0e201h		;4044   ; R1: 16K, pantalla, interrupcion, sprites de 16x16
	call 00047h		;4047   ; BIOS WRTVDP - Writes data in the VDP-register
L_404A:
	jr L_404A		;404a   ; aqui se queda el Z80 hasta la interrupcion, que no vuelve: pone la pila y sigue en 0x404C

; ----------------------------------------------------------------------
; ===== EL CUADRO (interrupcion) =====
; ----------------------------------------------------------------------
cuadro:		; La interrupcion del VDP: no vuelve. Sube los sprites, mueve las estrellas, el sonido, lee el mando, la pausa y da paso a la tarea 0
	ld sp,0e700h		;404c   ; pila nueva: lo que hubiera en la vieja (0x404A) se tira
	call 0013eh		;404f   ; BIOS RDVDP - Reads VDP status register | RDVDP: leer el estado baja la peticion de interrupcion
	ld bc,0c201h		;4052   ; R1 = 0xC2: sin interrupcion mientras se trabaja
	call 00047h		;4055   ; BIOS WRTVDP - Writes data in the VDP-register
	ld hl,(0e009h)		;4058   ; el contador de cuadros (0xE009)
	inc hl			;405b   ; un cuadro mas
	ld (0e009h),hl		;405c
	bit 0,l		;405f   ; en los cuadros impares...
	jr z,L_407B		;4061   ; par: la tabla tal cual
	ld hl,0e780h		;4063   ; ...la tabla de 0xE780 se copia a 0xE700 dada la vuelta: 32 sprites de 4 bytes metidos en la pila, del ultimo al primero
	ld sp,hl			;4066   ; la pila apunta a la tabla
	ld a,020h		;4067   ; 32 sprites
L_4069:
	ld e,(hl)			;4069   ; Y y X...
	inc l			;406a
	ld d,(hl)			;406b
	inc l			;406c
	ld c,(hl)			;406d   ; ...patron y color
	inc l			;406e
	ld b,(hl)			;406f
	inc l			;4070
	push bc			;4071   ; a la pila: quedan del ultimo al primero
	push de			;4072
	dec a			;4073   ; el siguiente
	jr nz,L_4069		;4074
	ld hl,0e700h		;4076   ; ...y se manda esa copia
	jr L_407E		;4079   ; a mandarla
L_407B:
	ld hl,0e780h		;407b   ; en los pares, la de 0xE780 tal cual: con mas de 4 en una linea, cada cuadro se apaga uno distinto (parpadean en vez de desaparecer)
L_407E:
	ld de,01b00h		;407e   ; LDIRVM: 128 bytes a la tabla de sprites (0x1B00)
	ld bc,00080h		;4081   ; 128 bytes
	call 0005ch		;4084   ; BIOS LDIRVM - Block transfers to VRAM from memory

; ----------------------------------------------------------------------
; Las estrellas: dos capas, cada una un punto que baja por su columna de caracteres
; ----------------------------------------------------------------------
	ld hl,0e061h		;4087   ; la capa 1: posicion en 0xE061
	ld a,(hl)			;408a   ; A = la posicion
	ld de,00100h		;408b   ; DE = la columna 0x100 de patrones
	push de			;408e   ; se guarda para pintar
	call estrella_borra		;408f   ; se borra el punto viejo (0x41AF pone 0x00)...
	ld a,(0e060h)		;4092   ; ...se suma la velocidad de 0xE060...
	add a,(hl)			;4095   ; posicion + velocidad
	ld (hl),a			;4096   ; la nueva
	pop de			;4097   ; DE otra vez
	call estrella_pinta		;4098   ; ...y se pinta en la nueva (0x41B3 pone 0x20)
	inc hl			;409b   ; la capa 2 (0xE062), a media velocidad (sra)
	ld a,(hl)			;409c   ; la posicion de la capa 2
	ld de,00120h		;409d   ; en los patrones de 0x120
	push de			;40a0
	call estrella_borra		;40a1   ; se borra
	ld a,(0e060h)		;40a4   ; la velocidad...
	sra a		;40a7   ; ...a la mitad
	add a,(hl)			;40a9   ; la nueva posicion
	ld (hl),a			;40aa
	pop de			;40ab   ; DE otra vez
	call estrella_pinta		;40ac   ; y se pinta
	call sonido		;40af   ; el motor de sonido, una vez por cuadro

; ----------------------------------------------------------------------
; El mando y el teclado: 0xE020 = direcciones, 0xE021 = disparo recien pulsado, 0xE023 = teclas de la fila 7 recien pulsadas
; ----------------------------------------------------------------------
	ld a,00fh		;40b2   ; PSG R15 = 0x8F: el puerto de mandos 1...
	ld e,08fh		;40b4   ; 0x8F: el puerto 1
	call 00093h		;40b6   ; BIOS WRTPSG - Writes data to PSG-register
	ld a,00eh		;40b9   ; ...R14 = lo que da (a nivel bajo)
	call 00096h		;40bb   ; BIOS RDPSG - Reads value from PSG-register
	ld (0e030h),a		;40be   ; se guarda
	ld a,00fh		;40c1   ; R15 = 0xCF: el puerto de mandos 2
	ld e,0cfh		;40c3   ; 0xCF: el puerto 2
	call 00093h		;40c5   ; BIOS WRTPSG - Writes data to PSG-register
	ld a,00eh		;40c8   ; R14 otra vez
	call 00096h		;40ca   ; BIOS RDPSG - Reads value from PSG-register
	ld hl,0e030h		;40cd   ; los dos puertos juntos: lo pulsado en cualquiera
	and (hl)			;40d0   ; AND: un bit a 0 en cualquiera de los dos
	ld (hl),a			;40d1   ; en 0xE030
	ld a,008h		;40d2   ; fila 8 del teclado: cursores y espacio
	call 00141h		;40d4   ; BIOS SNSMAT - Returns the value of the specified line from the keyboard matrix
	ld (0e031h),a		;40d7   ; la fila 8 guardada
	rlca			;40da   ; izquierda y derecha del teclado a C...
	rl c		;40db   ; bit 7 (derecha) a C
	rlca			;40dd
	rlca			;40de
	rlca			;40df
	rl c		;40e0   ; bit 4 (izquierda) a C
	ld a,(0e030h)		;40e2   ; ...con las del mando (bits 2-3)...
	rra			;40e5   ; los bits 2-3 del mando (izquierda, derecha)...
	rra			;40e6
	and c			;40e7   ; ...con los del teclado
	or 0fch		;40e8   ; ...0xE020: bit 0 = izquierda, bit 1 = derecha
	cpl			;40ea   ; a nivel alto
	ld (0e020h),a		;40eb   ; 0xE020: las direcciones
	ld a,005h		;40ee   ; fila 5: la X
	call 00141h		;40f0   ; BIOS SNSMAT - Returns the value of the specified line from the keyboard matrix
	ld (0e032h),a		;40f3   ; la fila 5 guardada
	or 05fh		;40f6   ; espacio (fila 8 bit 0), X y el boton A del mando, juntos
	ld c,a			;40f8   ; C = la fila 5 con solo la X (bit 5) importante
	rrca			;40f9   ; ...
	and c			;40fa   ; ...la X junto al resto...
	rrca			;40fb   ; ...
	ld c,a			;40fc   ; C = la mascara del disparo
	ld a,(0e030h)		;40fd   ; el mando...
	and c			;4100   ; ...con la X
	ld c,a			;4101
	add a,a			;4102   ; ...y el boton (bit 4)
	and c			;4103
	rlca			;4104   ; al bit 0
	rlca			;4105
	rlca			;4106
	ld c,a			;4107   ; C = el disparo de mando y X
	ld a,(0e031h)		;4108   ; la fila 8 (espacio en el bit 0)
	and c			;410b   ; junto
	or 0feh		;410c   ; solo el bit 0
	cpl			;410e   ; a nivel alto: 1 = disparo pulsado
	ld hl,0e022h		;410f   ; 0xE022 = disparo pulsado ahora; 0xE021 = solo lo que no lo estaba el cuadro antes
	ld c,(hl)			;4112   ; C = el del cuadro anterior
	ld (hl),a			;4113   ; el de este cuadro
	ld b,a			;4114   ; B = este cuadro
	ld a,c			;4115   ; el anterior...
	cpl			;4116   ; ...dado la vuelta...
	and b			;4117   ; ...y con el de ahora: solo lo recien pulsado
	ld (0e021h),a		;4118   ; 0xE021
	ld a,006h		;411b   ; fila 6, bit 1: CTRL
	call 00141h		;411d   ; BIOS SNSMAT - Returns the value of the specified line from the keyboard matrix
	and 002h		;4120   ; CTRL a nivel bajo
	ld a,0ffh		;4122   ; con CTRL pulsado, las 8 teclas de la fila 7; sin el, solo 0x9C (ESC, TAB, STOP y RET); de todas solo se usa STOP
	jr z,L_4128		;4124   ; con CTRL, todas
	ld a,09ch		;4126   ; sin CTRL, 0x9C
L_4128:
	ex af,af'			;4128   ; la mascara a A'
	ld a,007h		;4129   ; fila 7 (STOP, ESC, RET...)
	call 00141h		;412b   ; BIOS SNSMAT - Returns the value of the specified line from the keyboard matrix
	ld c,a			;412e   ; 0xE023 = las recien pulsadas, 0xE024 = las de este cuadro
	cpl			;412f   ; lo pulsado ahora a nivel alto
	ld b,a			;4130   ; B
	ld a,(0e024h)		;4131   ; lo de antes...
	and b			;4134   ; ...lo que no estaba pulsado antes
	ld b,a			;4135   ; B
	ex af,af'			;4136   ; la mascara
	and b			;4137   ; con ella
	ld (0e023h),a		;4138   ; 0xE023: las recien pulsadas
	ld a,c			;413b   ; la fila tal cual...
	or 000h		;413c   ; (un or 0 que no hace nada)
	ld (0e024h),a		;413e   ; ...para el cuadro siguiente
	ld hl,0e00ch		;4141   ; la pausa: 0xE00C
	ld a,(0e023h)		;4144   ; STOP (bit 4) la cambia
	and 010h		;4147   ; STOP?
	jr z,L_414F		;4149   ; no
	ld a,(hl)			;414b   ; si: se cambia la pausa
	xor 001h		;414c
	ld (hl),a			;414e
L_414F:
	ld a,(hl)			;414f   ; en pausa no se da paso a nadie
	dec a			;4150   ; 0xE00C = 1: en pausa
	jp z,L_415A		;4151   ; en pausa no se da paso
	ld de,0e500h		;4154   ; la tarea 0 (0xE500): el guion del juego, que da paso a las demas
	call pasa_a		;4157   ; la tarea 0
L_415A:
	ld a,(0e000h)		;415a   ; en partida (0xE000 = 1) se mira la puntuacion
	dec a			;415d   ; en partida...
	call z,parpadeo_score		;415e   ; ...el parpadeo de SCORE
	jp espera_cuadro		;4161   ; y a esperar el siguiente cuadro
pasa_a:		; Da paso a la tarea de DE (su bloque de 0x20 bytes): guarda la pila propia en su primer palabra y sigue con la suya
	ld hl,00000h		;4164   ; HL = la pila de quien llama
	add hl,sp			;4167   ; la pila de ahora
	ex de,hl			;4168   ; SP = el bloque de la tarea
	ld sp,hl			;4169   ; SP = el bloque de la tarea
	pop hl			;416a   ; HL = su pila guardada...
	push de			;416b   ; ...y en su lugar la de quien llama
	ld sp,hl			;416c   ; SP = la de la tarea: `ret` la despierta donde cedio
	ret			;416d   ; a la tarea
cede:		; La tarea actual se duerme hasta el siguiente paso: su pila a la primera palabra del bloque y vuelta a quien le dio paso
	ld hl,00000h		;416e   ; DE = la pila actual
	add hl,sp			;4171   ; la pila de ahora
	ld e,l			;4172   ; DE = ella
	ld d,h			;4173
	ld a,l			;4174   ; el principio del bloque (la pila vive dentro: and 0xE0)
	and 0e0h		;4175   ; el bloque es de 32 bytes
	ld l,a			;4177   ; su principio
	ld sp,hl			;4178   ; SP = el bloque
	pop hl			;4179   ; HL = la pila de quien dio paso...
	push de			;417a   ; ...y en su lugar la de la tarea
	ld sp,hl			;417b   ; y se vuelve con la pila de quien dio paso
	ret			;417c   ; a quien dio paso
crea_tareas:		; Las 11 tareas: cada bloque de 0x20 bytes desde 0xE500 lleva en +0 su pila (+0x1E) y en +0x1E la direccion de arranque de la tabla de 0x4197
	ld hl,0e500h		;417d   ; el primer bloque
	ld de,04197h		;4180   ; la tabla de arranques
	ld b,00bh		;4183   ; 11 tareas
L_4185:
	ld a,l			;4185   ; +0: la pila, que apunta a +0x1E del mismo bloque
	add a,01eh		;4186   ; +0x1E
	ld (hl),a			;4188   ; +0: la pila...
	inc l			;4189
	ld (hl),h			;418a   ; ...en el mismo bloque
	ld l,a			;418b   ; +0x1E: la direccion de arranque (el primer `ret` de 0x4164 salta ahi)
	ld a,(de)			;418c   ; la direccion de arranque...
	ld (hl),a			;418d   ; ...a +0x1E
	inc l			;418e
	inc de			;418f
	ld a,(de)			;4190   ; su byte alto
	ld (hl),a			;4191   ; a +0x1F
	inc hl			;4192   ; el bloque siguiente
	inc de			;4193   ; la entrada siguiente
	djnz L_4185		;4194   ; las 11
	ret			;4196

; ----------------------------------------------------------------------
; DATOS tareas: Las 11 tareas (direccion de arranque) y el 0x0000 de cierre:
;   0x41D7 guion, 0x4635, 0x4D04, 0x8003, 0x875A, 0x534E, 0x570B, 0x48E3,
;   0x8193, 0x5E5E, 0x5848
;   0x4197..0x41af  (24 bytes)
DATA_tareas:
	defb 0d7h,041h,035h,046h,004h,04dh,003h,080h,05ah,087h,04eh,053h,00bh,057h,0e3h,048h	; 4197  .A5F.M..Z.NS.W.H
	defb 093h,081h,05eh,05eh,048h,058h,000h,000h	; 41a7  ..^^HX..

; ======================================================================
; CODIGO 0x41af..0x4459  (682 bytes)
; ======================================================================


estrella_borra:		; Borra el punto de la estrella: el byte 0x00 en las tres tercios de la tabla de patrones (A/8 + DE)
	ld c,000h		;41af   ; C = 0: borrar
	jr L_41B5		;41b1
estrella_pinta:		; Pinta el punto de la estrella: el byte 0x20 (un pixel) en los tres tercios
	ld c,020h		;41b3   ; C = 0x20: pintar un pixel
L_41B5:
	srl a		;41b5   ; la fila del patron: posicion / 8
	srl a		;41b7   ; ...
	srl a		;41b9
	add a,e			;41bb   ; + la columna
	ld e,a			;41bc
	jr nc,L_41C0		;41bd
	inc d			;41bf
L_41C0:
	ex de,hl			;41c0   ; HL = la VRAM
	ld a,c			;41c1   ; WRTVRM en el primer tercio...
	call 0004dh		;41c2   ; BIOS WRTVRM - Writes data in VRAM
	ld a,h			;41c5   ; ...+0x800 el segundo...
	add a,008h		;41c6   ; +0x800: el segundo tercio
	ld h,a			;41c8
	ld a,c			;41c9   ; el byte
	call 0004dh		;41ca   ; BIOS WRTVRM - Writes data in VRAM
	ld a,h			;41cd   ; ...+0x1000 el tercero
	add a,008h		;41ce   ; +0x800: el tercero
	ld h,a			;41d0
	ld a,c			;41d1   ; el byte
	call 0004dh		;41d2   ; BIOS WRTVRM - Writes data in VRAM
	ex de,hl			;41d5   ; DE otra vez
	ret			;41d6

; ----------------------------------------------------------------------
; ===== TAREA 0: EL GUION DEL JUEGO =====
; ----------------------------------------------------------------------
guion:		; Tarea 0: titulo, espera del espacio, la partida y el fin de partida
	call titulo		;41d7   ; el titulo en pantalla
L_41DA:
	call cede		;41da   ; cada cuadro: el disparo empieza la partida
	ld a,(0e021h)		;41dd   ; el disparo recien pulsado
	and a			;41e0
	jr nz,L_41E5		;41e1   ; pulsado: a jugar
	jr L_41DA		;41e3   ; si no, otro cuadro
L_41E5:
	call vdp_partida		;41e5   ; la partida: pantalla limpia
	ld a,001h		;41e8   ; 0xE000 = 1: en partida
	ld (0e000h),a		;41ea   ; en partida
	ld (0e250h),a		;41ed   ; los tres canales de la musica de empezar
	ld (0e258h),a		;41f0   ; los tres canales
	ld (0e260h),a		;41f3   ; de la musica de empezar
	call nueva_partida		;41f6   ; pone las variables de la partida
	call pantalla_partida		;41f9   ; la pantalla de juego
	ld hl,045f8h		;41fc   ; el texto de 0x45F8 (GAME START)
	call texto		;41ff   ; GAME START
L_4202:
	call cede		;4202   ; espera a que acabe la musica (0xE250)
	call marcador		;4205   ; los marcadores
	ld a,(0e250h)		;4208   ; la musica sigue?
	and a			;420b
	jr nz,L_4202		;420c   ; si: otro cuadro
	ld hl,045f8h		;420e   ; se borra 0x45F8...
	call texto_borra		;4211   ; se borra GAME START
	ld hl,04605h		;4214   ; ...y sale 0x4605 (READY!) 90 cuadros
	call texto		;4217   ; READY!
	ld b,05ah		;421a   ; 90 cuadros
L_421C:
	push bc			;421c
	call cede		;421d   ; uno
	pop bc			;4220
	djnz L_421C		;4221   ; los 90
	call nave_nueva		;4223   ; la nave en su sitio
	ld hl,04605h		;4226   ; se borra el letrero
	call texto_borra		;4229
nueva_fase:		; Una fase: la pone, espera a que entre la formacion y despues da paso a todas las tareas de la partida hasta que acaba
	call fase_nueva		;422c   ; la fase siguiente
	call formacion_vacia		;422f   ; la formacion de cero
	ld hl,0e074h		;4232   ; 0xE074 = 0xFF: mientras sea distinto de 0, la formacion esta entrando
	ld (hl),0ffh		;4235   ; 0xFF: empieza la fase (la tarea 3 pone el letrero)
L_4237:
	call cede		;4237   ; cada cuadro, las tareas de la entrada
	ld de,0e560h		;423a   ; la tarea 3: el letrero
	call pasa_a		;423d   ; ...
	ld de,0e520h		;4240   ; la tarea 1: la formacion
	call pasa_a		;4243
	ld de,0e5a0h		;4246   ; la tarea 5: la nave segun la fase
	call pasa_a		;4249
	ld de,0e580h		;424c   ; la tarea 4: rayo y explosiones
	call pasa_a		;424f
	ld de,0e5c0h		;4252   ; la tarea 6: los disparos
	call pasa_a		;4255
	ld de,0e640h		;4258   ; la tarea 10: las balas
	call pasa_a		;425b
	ld a,(0e074h)		;425e   ; la formacion entrando...
	and a			;4261
	jr nz,L_4237		;4262   ; ...todavia: otro cuadro
	ld a,(0e00dh)		;4264   ; 0xE00D = 3: sin naves
	cp 003h		;4267   ; 3 = desafio
	jp z,fase_bonus		;4269
partida_cuadro:		; Un cuadro de partida: da paso a las tareas de la nave, los disparos, los enemigos, la formacion y las colisiones
	call cede		;426c   ; un cuadro
	ld de,0e620h		;426f   ; la tarea 9: el ritmo
	call pasa_a		;4272
	ld de,0e520h		;4275   ; la tarea 1: la formacion
	call pasa_a		;4278
	ld de,0e5e0h		;427b   ; la tarea 7: quien ataca
	call pasa_a		;427e
	ld de,0e540h		;4281   ; la tarea 2: los que vuelan
	call pasa_a		;4284
	ld de,0e5a0h		;4287   ; la tarea 5: la nave segun la fase
	call pasa_a		;428a
	ld de,0e580h		;428d   ; la tarea 4: rayo y explosiones
	call pasa_a		;4290
	ld de,0e5c0h		;4293   ; la tarea 6: los disparos
	call pasa_a		;4296
	ld de,0e640h		;4299   ; la tarea 10: las balas
	call pasa_a		;429c
	ld de,0e600h		;429f   ; la tarea 8: los choques
	call pasa_a		;42a2
	call marcador		;42a5   ; los marcadores
	ld a,(0e028h)		;42a8   ; la fase 3, 9 y 11 no cuentan el tiempo
	cp 003h		;42ab   ; fase 3 (la nave rescatada baja)
	jp z,L_42EC		;42ad
	cp 00bh		;42b0   ; fase 11 (la rescatada pasa a ser la del jugador)
	jp z,L_42EC		;42b2
	cp 009h		;42b5   ; fase 9 (la nave explota)
	jp z,L_42EC		;42b7
	ld hl,0e017h		;42ba   ; 0xE017: el reloj de la nave capturada / de la reaparicion (0 = parado)
	ld a,(hl)			;42bd   ; el reloj
	and a			;42be
	jr z,L_42F3		;42bf   ; parado
	inc (hl)			;42c1   ; un cuadro mas
	ld b,a			;42c2
	dec a			;42c3   ; era el primero?
	jr nz,L_42CF		;42c4
	ld hl,0e00dh		;42c6   ; la primera vez: guarda las naves (0xE00D) en 0xE019 y las deja a 0 mientras dura
	ld a,(hl)			;42c9   ; las naves...
	ld (0e019h),a		;42ca   ; ...guardadas...
	ld (hl),000h		;42cd   ; ...y a 0 mientras tanto
L_42CF:
	ld a,b			;42cf   ; hasta 120 cuadros
	cp 078h		;42d0   ; menos de 120 cuadros?
	jp c,L_42E4		;42d2
	ld a,078h		;42d5   ; 120 como mucho
	ld (0e017h),a		;42d7
	ld a,(0e4d7h)		;42da   ; pasado el tiempo: si ya no queda nadie en la formacion (0xE4D7 = 0), fin de la vida
	and a			;42dd   ; nadie volando:
	jp z,vida_perdida		;42de   ; la vida se acaba
	jp partida_cuadro		;42e1   ; otro cuadro
L_42E4:
	ld a,(0e028h)		;42e4   ; en la fase 11 el reloj no corre
	sub 00bh		;42e7   ; en la fase 11...
	jp nz,partida_cuadro		;42e9   ; ...no
L_42EC:
	xor a			;42ec   ; el reloj a 0
	ld (0e017h),a		;42ed
	jp partida_cuadro		;42f0
L_42F3:
	ld a,(0e010h)		;42f3   ; sin reloj: sigue mientras quede algo vivo (0xE010, 0xE4D7, 0xE092)...
	ld hl,0e4d7h		;42f6   ; los que vuelan...
	or (hl)			;42f9
	ld hl,0e092h		;42fa   ; ...y las balas
	or (hl)			;42fd
	jp nz,partida_cuadro		;42fe   ; queda algo: otro cuadro
	ld a,(0e028h)		;4301   ; ...o en la fase 5
	cp 005h		;4304   ; la fase 5 tampoco acaba
	jp z,partida_cuadro		;4306
	jp nueva_fase		;4309   ; todo muerto: la fase siguiente
vida_perdida:		; La nave ha caido: si quedan naves, STAGE otra vez 90 cuadros; si no, GAME OVER y los resultados
	xor a			;430c   ; el reloj...
	ld (0e017h),a		;430d
	ld (0e018h),a		;4310   ; ...y la reaparicion a 0
	ld a,(0e019h)		;4313   ; las naves guardadas...
	ld (0e00dh),a		;4316   ; ...vuelven
	ld a,(0e00eh)		;4319   ; 0xE00E: las naves que quedan
	and a			;431c   ; sin naves de reserva:
	jp z,L_4347		;431d   ; GAME OVER
	ld hl,04605h		;4320   ; quedan: el letrero de la fase 90 cuadros, con la formacion y las explosiones en marcha
	call texto		;4323   ; el letrero de la fase
	ld b,05ah		;4326   ; 90 cuadros
L_4328:
	push bc			;4328
	call cede		;4329   ; un cuadro
	ld de,0e520h		;432c   ; con la formacion...
	call pasa_a		;432f
	ld de,0e580h		;4332   ; ...y las explosiones
	call pasa_a		;4335
	pop bc			;4338
	djnz L_4328		;4339   ; los 90
	call nave_nueva		;433b   ; la nave nueva
	ld hl,04605h		;433e   ; se borra el letrero
	call texto_borra		;4341
	jp partida_cuadro		;4344   ; y a jugar
L_4347:
	ld hl,0460fh		;4347   ; no quedan: GAME OVER 240 cuadros
	call texto		;434a   ; GAME OVER
	ld b,0f0h		;434d   ; 240 cuadros
L_434F:
	push bc			;434f
	call cede		;4350   ; un cuadro
	ld de,0e520h		;4353   ; la formacion sigue
	call pasa_a		;4356
	pop bc			;4359
	djnz L_434F		;435a   ; los 240
	call sprites_fuera		;435c   ; pantalla limpia y sonido callado
	call fondo_pinta		;435f   ; el fondo limpio
	ld hl,045b3h		;4362   ; los 4 textos de los resultados (0x45B3...)
	ld b,004h		;4365   ; 4 textos encadenados
L_4367:
	push bc			;4367
	call texto		;4368   ; uno
	pop bc			;436b
	djnz L_4367		;436c   ; los 4
	call resultados_cuenta		;436e   ; el record
	ld hl,01951h		;4371   ; los disparos (0xE0F6, 5 cifras) en la fila de SHOTS FIRED
	ld de,0e0f6h		;4374   ; los disparos en BCD
	ld bc,00305h		;4377   ; 3 bytes, ceros a la izquierda en blanco
	call cifras_grandes		;437a
	ld hl,019b1h		;437d   ; los aciertos (0xE0F9) en la de NUMBER OF HITS
	ld de,0e0f9h		;4380   ; los aciertos
	ld bc,00305h		;4383
	call cifras_grandes		;4386
	ld hl,(0e0f0h)		;4389   ; 0xE0F0 = 0 (ningun disparo): sin porcentaje
	ld a,h			;438c   ; HL = 0?
	or l			;438d
	jr z,L_439A		;438e   ; sin disparos: sin porcentaje
	ld hl,(0e0f2h)		;4390   ; 0xE0F2 = 0 (ningun disparo perdido): el texto de 0x45EF
	ld a,h			;4393   ; 0xE0F2 = 0?
	or l			;4394
	jr z,porcentaje_lleno		;4395   ; ningun disparo perdido
	call porcentaje		;4397   ; el porcentaje: aciertos / disparos
L_439A:
	ld hl,01a13h		;439a   ; el entero del porcentaje...
	ld de,0e0feh		;439d   ; la parte entera
	ld bc,00201h		;43a0   ; 1 byte (dos cifras), un cero en blanco
	call cifras_grandes		;43a3
	ld hl,01a15h		;43a6   ; ...el punto (0x8D) y el signo % (0x6B)
	ld a,08dh		;43a9   ; el punto
	call 0004dh		;43ab   ; BIOS WRTVRM - Writes data in VRAM
	ld hl,01a17h		;43ae   ; la decima...
	ld a,06bh		;43b1   ; ...el signo %
	call 0004dh		;43b3   ; BIOS WRTVRM - Writes data in VRAM
L_43B6:
	ld a,001h		;43b6   ; la musica de los resultados en los tres canales
	ld (0e2c0h),a		;43b8   ; la musica de los resultados...
	ld (0e2c8h),a		;43bb   ; ...en los tres...
	ld (0e2d0h),a		;43be   ; ...canales
	ld bc,00600h		;43c1   ; 1536 cuadros, o hasta que se pulse el disparo
L_43C4:
	push bc			;43c4   ; la cuenta
	call cede		;43c5   ; un cuadro
	pop bc			;43c8
	ld a,(0e021h)		;43c9   ; el disparo...
	and a			;43cc
	jr nz,L_43D4		;43cd   ; ...corta la espera
	dec bc			;43cf   ; uno menos
	ld a,c			;43d0
	or b			;43d1
	jr nz,L_43C4		;43d2   ; los 1536
L_43D4:
	xor a			;43d4   ; se calla y se acaba la partida (0xE000 = 0): al titulo
	ld (0e2c0h),a		;43d5   ; se calla...
	ld (0e2c8h),a		;43d8
	ld (0e2d0h),a		;43db
	ld (0e000h),a		;43de   ; fuera de partida
	call cede		;43e1   ; un cuadro
	call sprites_fuera		;43e4   ; sin sprites
	jp guion		;43e7   ; al titulo
porcentaje_lleno:		; Ningun disparo perdido (0xE0F2 = 0): el texto de 0x45EF, 100.0 %, en vez de la cuenta
	ld hl,045efh		;43ea   ; 100.0 %
	call texto		;43ed   ; a la pantalla
	jr L_43B6		;43f0   ; y la musica
fase_bonus:		; Fin de la fase de desafio: espera a que salgan todos y despues el recuento con el guion de 0x4459
	call cede		;43f2   ; un cuadro
	ld de,0e5e0h		;43f5   ; la tarea 7
	call pasa_a		;43f8
	ld de,0e540h		;43fb   ; la tarea 2
	call pasa_a		;43fe
	ld de,0e5a0h		;4401   ; la tarea 5
	call pasa_a		;4404
	ld de,0e580h		;4407   ; la tarea 4
	call pasa_a		;440a
	ld de,0e5c0h		;440d   ; la tarea 6
	call pasa_a		;4410
	ld de,0e600h		;4413   ; la tarea 8
	call pasa_a		;4416
	call marcador		;4419   ; los marcadores
	ld a,(0e00dh)		;441c   ; 0xE00D: mientras quede alguien de la fase
	and a			;441f   ; quedan?
	jp nz,fase_bonus		;4420   ; si: otro cuadro
	ld hl,04459h		;4423   ; el guion: entradas de 3 bytes [cuadros][direccion] desde 0x4459
	xor a			;4426   ; la cuenta de cuadros a 0...
	push af			;4427   ; ...a la pila...
	push hl			;4428   ; ...con la entrada
bonus_paso:		; Un cuadro del recuento: da paso a la nave y a los disparos, y cuando se cumplen los cuadros de la entrada pasa a la siguiente y salta a su direccion
	call cede		;4429   ; un cuadro
	ld de,0e5a0h		;442c   ; la tarea 5
	call pasa_a		;442f
	ld de,0e580h		;4432   ; la tarea 4
	call pasa_a		;4435
	ld de,0e5c0h		;4438   ; la tarea 6
	call pasa_a		;443b
	ld de,0e640h		;443e   ; la tarea 10
	call pasa_a		;4441
	call marcador		;4444   ; los marcadores
	pop hl			;4447   ; A = los cuadros que lleva la entrada; HL = la entrada
	pop af			;4448   ; los cuadros que lleva
	cp (hl)			;4449   ; cumplidos: la entrada siguiente, desde 0
	inc a			;444a   ; uno mas
	jr c,L_4451		;444b   ; no ha llegado: la misma entrada
	inc hl			;444d   ; la siguiente (3 bytes)
	inc hl			;444e
	inc hl			;444f
	xor a			;4450   ; desde 0
L_4451:
	push af			;4451   ; se guardan cuadros...
	push hl			;4452   ; ...y entrada
	inc hl			;4453   ; la direccion de la entrada
	ld a,(hl)			;4454   ; la direccion...
	inc hl			;4455
	ld h,(hl)			;4456
	ld l,a			;4457
	jp (hl)			;4458   ; ...y alli

; ----------------------------------------------------------------------
; DATOS guion_bonus: 10 entradas [cuadros][direccion]: 150 nada, 1 la musica,
;   30 NUMBER OF HITS, 60 el numero, 60 BONUS o PERFECT, 150 parpadeo, 240 la
;   cuenta, 1 sin parpadeo, 60 nada, 1 salir
;   0x4459..0x4477  (30 bytes)
DATA_guion_bonus:
	defb 096h,0a7h,044h,001h,077h,044h,01eh,0a1h,044h,03ch,0aah,044h,03ch,0b9h,044h,096h	; 4459  ..D.wD..D<.D<.D.
	defb 031h,045h,0f0h,0fch,044h,001h,023h,045h,03ch,0a7h,044h,001h,050h,045h	; 4469  1E..D.#E<.D.PE

; ======================================================================
; CODIGO 0x4477..0x456c  (245 bytes)
; ======================================================================


bonus_musica:		; Los 40 aciertos (0xE0A0 = 0x28) llevan la musica de PERFECT (0xE0A3 = 1); si no, la normal
	ld a,(0e0a0h)		;4477   ; los aciertos
	cp 028h		;447a   ; 40: todos
	jr nz,L_448F		;447c   ; no
	ld a,001h		;447e   ; la musica de PERFECT...
	ld (0e288h),a		;4480
	ld (0e290h),a		;4483
	ld (0e298h),a		;4486
	ld (0e0a3h),a		;4489   ; ...y 0xE0A3 = 1
	jp bonus_paso		;448c   ; sigue
L_448F:
	ld a,001h		;448f   ; la musica normal...
	ld (0e2a0h),a		;4491
	ld (0e2a8h),a		;4494
	ld (0e2b8h),a		;4497
	xor a			;449a   ; ...y 0xE0A3 = 0
	ld (0e0a3h),a		;449b
	jp bonus_paso		;449e
bonus_texto:		; NUMBER OF HITS
	ld hl,0456ch		;44a1   ; NUMBER OF HITS
	call texto		;44a4
bonus_nada:		; Entrada sin nada que hacer
	jp bonus_paso		;44a7   ; sigue
bonus_aciertos:		; El numero de aciertos en pantalla
	ld hl,01913h		;44aa   ; en la fila de NUMBER OF HITS
	ld de,0e0a0h		;44ad   ; los aciertos
	ld bc,00101h		;44b0   ; un byte, un cero en blanco
	call escribe_bcd		;44b3   ; en BCD
	jp bonus_paso		;44b6
bonus_premio:		; SPECIAL BONUS o BONUS: con 40 aciertos el premio pasa a 100 (x 100 = 10000 puntos)
	ld a,(0e0a3h)		;44b9   ; PERFECT?
	and a			;44bc
	ld hl,0458dh		;44bd   ; BONUS
	jr z,L_44C5		;44c0
	ld hl,0457dh		;44c2   ; SPECIAL BONUS
L_44C5:
	call texto		;44c5
	ld hl,0e0a0h		;44c8   ; los aciertos
	ld a,(hl)			;44cb
	cp 028h		;44cc   ; 40?
	jr nz,L_44D2		;44ce
	ld (hl),064h		;44d0   ; el premio pasa a 100 (10000 puntos)
L_44D2:
	call bonus_cifra		;44d2   ; el premio en pantalla
	ld hl,0459bh		;44d5   ; el texto de detras
	call texto		;44d8
	jp bonus_paso		;44db   ; sigue
bonus_cifra:		; El premio en pantalla: x 100 puntos; con 100 o mas, el texto de 0x4595 (10000)
	ld de,0e0a0h		;44de   ; el premio (x 100 puntos)
	ld a,(de)			;44e1
	cp 064h		;44e2   ; 100 o mas?
	jr nc,L_44F6		;44e4   ; si: 10000
	ld hl,01988h		;44e6   ; el caracter de delante...
	xor a			;44e9   ; ...en blanco
	call 0004dh		;44ea   ; BIOS WRTVRM - Writes data in VRAM
	ld hl,01989h		;44ed   ; las cifras
	ld bc,00102h		;44f0   ; un byte, dos ceros en blanco
	jp escribe_bcd		;44f3   ; en BCD
L_44F6:
	ld hl,04595h		;44f6   ; 10000
	jp texto		;44f9   ; a la pantalla
bonus_cuenta:		; Cada cuadro resta 1 al premio y suma 100 puntos, hasta 0
	ld a,(0e2b8h)		;44fc   ; la musica del bonus (voz 37) aun suena?
	and a			;44ff   ; si: solo parpadeo
	jr nz,bonus_parpadeo		;4500
	ld a,(0e2b0h)		;4502   ; la musica de la cuenta ya suena?
	and a			;4505
	jr nz,L_4510		;4506   ; si
	ld a,(0e0a3h)		;4508   ; sin PERFECT, suena
	xor 001h		;450b
	ld (0e2b0h),a		;450d
L_4510:
	ld hl,0e0a0h		;4510   ; el premio
	ld a,(hl)			;4513
	and a			;4514
	jr z,L_4527		;4515   ; a 0: se acaba
	dec (hl)			;4517   ; uno menos
	ld de,00100h		;4518   ; 100 puntos
	call suma_bcd		;451b   ; a los puntos
	call bonus_cifra		;451e   ; y en pantalla
	jr bonus_parpadeo		;4521
bonus_sin_parpadeo:		; El letrero queda fijo
	xor a			;4523   ; A' = 0: sin parpadeo
	ex af,af'			;4524
	jr L_4537		;4525
L_4527:
	xor a			;4527   ; se calla la cuenta
	ld (0e2b0h),a		;4528
	ld hl,045a4h		;452b   ; y se borra
	call texto_borra		;452e
bonus_parpadeo:		; PERFECT parpadea cada 16 cuadros
	ld a,(0e009h)		;4531   ; cada 16 cuadros
	and 010h		;4534
	ex af,af'			;4536
L_4537:
	ld a,(0e0a3h)		;4537   ; PERFECT?
	and a			;453a
	jp z,bonus_paso		;453b   ; no
	ld hl,045a7h		;453e   ; el letrero
	ex af,af'			;4541
	jr nz,L_454A		;4542   ; la mitad del tiempo se borra
	call texto		;4544   ; la otra se pone
	jp bonus_paso		;4547
L_454A:
	call texto_borra		;454a   ; borrado
	jp bonus_paso		;454d
bonus_fin:		; Fin del recuento: se borra y la fase siguiente
	call fondo_pinta		;4550   ; el fondo limpio
	pop hl			;4553   ; fuera la entrada...
	pop hl			;4554   ; ...y los cuadros
	jp nueva_fase		;4555   ; la fase siguiente
escribe_bcd:		; Escribe el byte de DE pasado a BCD (sumando 1 con daa B veces) en la VRAM HL
	push bc			;4558   ; B y C se guardan
	ld a,(de)			;4559   ; el valor
	ld de,0e030h		;455a   ; a 0xE030
	and a			;455d
	jr z,L_4567		;455e   ; 0: 0
	ld b,a			;4560   ; B veces...
	xor a			;4561   ; ...desde 0...
L_4562:
	add a,001h		;4562   ; ...sumar 1...
	daa			;4564   ; ...en decimal
	djnz L_4562		;4565
L_4567:
	ld (de),a			;4567   ; 0xE030 = el valor en BCD
	pop bc			;4568
	jp cifras_grandes		;4569   ; y se escribe

; ----------------------------------------------------------------------
; DATOS textos_partida: Textos [VRAM][largo][letras]: NUMBER OF HITS, SPECIAL
;   BONUS, BONUS, 00 PTS, PERFECT!, -RESULTS-, SHOTS FIRED, NUMBER OF HITS,
;   HIT-MISS RATIO, 100.0 %, GAME START, READY!, GAME OVER, HIGH, SCORE
;   0x456c..0x4632  (198 bytes)
DATA_textos_partida:
	defb 004h,019h,00eh,07eh,085h,07dh,072h,075h,082h,027h,07fh,076h,020h,078h,079h,084h	; 456c  ...~.}ru.'.v xy.
	defb 083h,046h,019h,00dh,013h,010h,005h,003h,009h,001h,00ch,022h,002h,00fh,00eh,015h	; 457c  .F........."....
	defb 013h,04ah,019h,005h,072h,07fh,07eh,085h,083h,088h,019h,003h,061h,060h,060h,08bh	; 458c  .J..r.~.....a``.
	defb 019h,006h,060h,060h,000h,080h,084h,083h,08bh,019h,002h,0a9h,018h,009h,010h,005h	; 459c  ..``............
	defb 012h,006h,005h,003h,014h,027h,01eh,0e8h,018h,009h,01ch,012h,005h,013h,015h,00ch	; 45ac  .....'..........
	defb 014h,013h,01ch,043h,019h,00bh,083h,078h,07fh,084h,083h,000h,076h,079h,082h,075h	; 45bc  ...C...x....vy.u
	defb 074h,0a3h,019h,00eh,07eh,085h,07dh,072h,075h,082h,000h,07fh,076h,000h,078h,079h	; 45cc  t...~.}ru...v.xy
	defb 084h,083h,003h,01ah,00eh,078h,079h,084h,08bh,07dh,079h,083h,083h,000h,082h,071h	; 45dc  .....xy..}y....q
	defb 084h,079h,07fh,012h,01ah,006h,061h,060h,060h,08dh,060h,06bh,068h,019h,00ah,077h	; 45ec  .y....a``.`kh..w
	defb 071h,07dh,075h,000h,083h,084h,071h,082h,084h,0a9h,019h,007h,012h,005h,001h,004h	; 45fc  q}u...q.........
	defb 019h,025h,01eh,0a8h,019h,009h,077h,071h,07dh,075h,000h,07fh,086h,075h,082h,019h	; 460c  .%....wq}u...u..
	defb 018h,004h,008h,009h,007h,008h,03ah,018h,005h,013h,003h,00fh,012h,005h,099h,018h	; 461c  ......:.........
	defb 005h,013h,003h,00fh,012h,005h	; 462c

; ======================================================================
; CODIGO 0x4632..0x4878  (582 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== TAREA 1: LA FORMACION, DIBUJADA CON CARACTERES =====
; ----------------------------------------------------------------------
formacion_cede:		; Cede el cuadro y vuelve a empezar
	call cede		;4632   ; un cuadro
formacion:		; Tarea 1: los enemigos quietos en la formacion no son sprites: se pintan en patrones de caracteres que se rehacen a trozos, 8 trozos por paso, y la formacion se mece de lado a lado
	ld hl,0e8d0h		;4635   ; 13 x 16 bytes desde 0xE8D0 a cero: el trozo de nombres que se monta
	ld b,00dh		;4638   ; 13 bloques de 16 bytes
	call borra_bloques		;463a   ; a cero
	ld hl,0e051h		;463d   ; 0xE051: el trozo (0-8) dentro del paso
	ld a,(hl)			;4640   ; el trozo...
	inc a			;4641   ; ...el siguiente
	cp 009h		;4642   ; hasta 8
	jr c,L_4652		;4644   ; dentro del paso
	ld de,0e052h		;4646   ; completo un paso: 0xE052 = el paso del vaiven (0-15)
	ld a,(de)			;4649   ; el paso del vaiven...
	inc a			;464a   ; ...el siguiente
	cp 010h		;464b   ; 16 pasos
	jr c,L_4650		;464d   ; dentro
	xor a			;464f   ; vuelve a 0
L_4650:
	ld (de),a			;4650   ; el paso
	xor a			;4651   ; el trozo 0
L_4652:
	ld (hl),a			;4652   ; el trozo
	dec a			;4653   ; el trozo 0: no se pinta, se ponen las naves de reserva y se mueve la formacion
	jp m,reservas		;4654   ; el trozo 0: las reservas
	add a,a			;4657   ; cada trozo, 8 bytes de la tabla 0x4878
	add a,a			;4658   ; x 8: la entrada del trozo
	add a,a			;4659
	ld hl,04878h		;465a   ; en la tabla
	add a,l			;465d
	ld l,a			;465e
	jr nc,L_4662		;465f
	inc h			;4661
L_4662:
	push hl			;4662   ; IX = la entrada
	pop ix		;4663
	ld l,(hl)			;4665   ; los nombres de las dos filas del trozo desde la copia de la pantalla en 0xEF00 (byte 0 = columna)
	ld h,0efh		;4666   ; la fila en la copia del fondo (0xEF00 + byte 0)
	ld de,0e8d0h		;4668   ; a 0xE8D0
	ld bc,0000ch		;466b   ; 12 nombres de la fila de arriba
	ldir		;466e
	ld c,014h		;4670   ; la fila de debajo: 20 mas alla
	add hl,bc			;4672
	ld c,00ch		;4673   ; 12 nombres
	ldir		;4675
	ld a,(ix+001h)		;4677   ; los 12 + 12 nombres de los patrones que se van a rehacer (byte 1 = el primero)
	ld b,00ch		;467a   ; 12 patrones para la fila de arriba...
L_467C:
	ld (de),a			;467c   ; ...los nombres que se van a rehacer...
	inc e			;467d
	inc a			;467e   ; ...de dos en dos (pares)
	inc a			;467f
	djnz L_467C		;4680
	ld b,00ch		;4682   ; 12 para la de abajo
	sub 017h		;4684   ; los impares, empezando 0x17 antes
L_4686:
	ld (de),a			;4686
	inc e			;4687
	inc a			;4688
	inc a			;4689
	djnz L_4686		;468a
	ld a,(0e051h)		;468c   ; la columna desplazada: 0xE387 sale de la tabla 0xE389 segun el trozo
	dec a			;468f   ; el trozo - 1...
	and 006h		;4690   ; ...par: cada pareja de trozos usa la misma columna
	ld hl,0e389h		;4692   ; la tabla de desplazamientos de 0xE389
	add a,l			;4695
	ld l,a			;4696
	ld c,(hl)			;4697   ; la pareja
	inc l			;4698
	ld b,(hl)			;4699
	ld (0e387h),bc		;469a   ; a 0xE387
	ld a,c			;469e   ; menos el desplazamiento...
	neg		;469f
	add a,(ix+007h)		;46a1   ; ...mas la x del trozo
	ld c,a			;46a4   ; C = la x de la primera columna
	ld a,(ix+002h)		;46a5   ; los 5 desplazamientos de las columnas del trozo (0xE35A + byte 2)
	add a,05ah		;46a8   ; 0xE35A + la casilla: la y de las 5 casillas
	ld l,a			;46aa
	ld h,0e3h		;46ab   ; en 0xE3xx
	ld b,005h		;46ad   ; 5 casillas
L_46AF:
	ld (hl),c			;46af   ; la misma y
	inc l			;46b0
	djnz L_46AF		;46b1   ; las 5
	ld l,(ix+002h)		;46b3   ; las 5 casillas de la formacion de este trozo (0xE300 + byte 2)
	ld h,0e3h		;46b6   ; HL = la primera casilla del trozo
	ld a,l			;46b8   ; por encima de la casilla 25: mariposas
	cp 019h		;46b9
	ex af,af'			;46bb   ; a F'
	ld a,(0e052h)		;46bc   ; filas pares e impares se mecen al reves: tablas 0x48C0 y 0x48C8
	ld c,a			;46bf   ; C = el paso
	and 007h		;46c0   ; el paso dentro de la mitad
	bit 0,l		;46c2   ; fila par o impar
	jr z,L_46D5		;46c4
	ld de,048c0h		;46c6   ; la tabla de las impares
	add a,e			;46c9
	ld e,a			;46ca
	jr nc,L_46CE		;46cb
	inc d			;46cd
L_46CE:
	ld a,c			;46ce   ; la primera mitad...
	cp 008h		;46cf
	jr c,L_46E2		;46d1   ; ...abre
	jr L_4700		;46d3   ; la segunda cierra
L_46D5:
	ld de,048c8h		;46d5   ; la tabla de las pares
	add a,e			;46d8
	ld e,a			;46d9
	jr nc,L_46DD		;46da
	inc d			;46dc
L_46DD:
	ld a,c			;46dd   ; la primera mitad...
	cp 008h		;46de
	jr c,L_4700		;46e0   ; ...cierra
L_46E2:
	ld a,(de)			;46e2   ; la primera mitad del vaiven: cada bit de la tabla adelanta la columna 2 pixeles
	ex de,hl			;46e3   ; DE = las casillas
	ld hl,0002dh		;46e4   ; HL = sus x (+0x2D)
	add hl,de			;46e7
	rlca			;46e8   ; el bit 7 primero
	ld c,a			;46e9   ; C = los bits
	ld b,005h		;46ea   ; 5 casillas
L_46EC:
	rlc c		;46ec   ; un bit
	jr nc,L_46F2		;46ee   ; 0: no se mueve
	dec (hl)			;46f0   ; 2 pixeles a la izquierda
	dec (hl)			;46f1
L_46F2:
	ld a,(de)			;46f2   ; la casilla
	and a			;46f3
	jr z,L_46F9		;46f4   ; vacia: nada
	call pinta_enemigo		;46f6   ; se pinta
L_46F9:
	inc de			;46f9   ; la siguiente
	inc hl			;46fa
	djnz L_46EC		;46fb   ; las 5
	jp formacion_sube		;46fd   ; a subir el trozo
L_4700:
	ld a,(de)			;4700   ; la segunda mitad: la retrasa
	ex de,hl			;4701   ; DE = las casillas
	ld hl,0002dh		;4702   ; HL = sus x
	add hl,de			;4705
	rlca			;4706   ; el bit 7 primero
	ld c,a			;4707
	ld b,005h		;4708   ; 5 casillas
L_470A:
	rlc c		;470a   ; un bit
	jr nc,L_4710		;470c
	inc (hl)			;470e   ; 2 pixeles a la derecha
	inc (hl)			;470f
L_4710:
	ld a,(de)			;4710   ; la casilla
	and a			;4711
	jr z,L_4717		;4712
	call pinta_enemigo		;4714   ; se pinta
L_4717:
	inc de			;4717   ; la siguiente
	inc hl			;4718
	djnz L_470A		;4719
	jp formacion_sube		;471b   ; a subir el trozo
reservas:		; El trozo 0: las naves de reserva abajo a la izquierda (parpadean cada 4 pasos) y el vaiven entero de la formacion
	ld a,(0e053h)		;471e   ; el contador de parpadeo de las reservas
	inc a			;4721
	ld (0e053h),a		;4722   ; uno mas
	ld de,0e300h		;4725   ; las 4 casillas de 0xE300: 1 = jefe, 2 = jefe tocado, otro = nada
	ld hl,01849h		;4728   ; el sitio de la primera, arriba
	ld b,004h		;472b   ; 4 casillas
L_472D:
	push bc			;472d
	ld a,(de)			;472e   ; lo que hay en ella
	inc de			;472f
	push de			;4730
	push hl			;4731
	dec a			;4732   ; 1: jefe
	jr z,reserva_jefe		;4733
	dec a			;4735   ; 2: jefe tocado
	jr z,reserva_tocada		;4736
	jr reserva_vacia		;4738   ; otra cosa: vacia
L_473A:
	pop hl			;473a   ; HL y DE...
	pop de			;473b
	inc hl			;473c   ; dos columnas a la derecha
	inc hl			;473d
	pop bc			;473e
	djnz L_472D		;473f   ; las 4
	ld a,(0e052h)		;4741   ; el vaiven: segun el paso (0xE052, bit 3 = sentido)...
	ld de,0ffffh		;4744   ; DE = -1...
	bit 3,a		;4747   ; ...en la primera mitad del vaiven
	jr z,L_474F		;4749
	ld de,00001h		;474b   ; +1 en la segunda
	cpl			;474e   ; y el paso al reves
L_474F:
	and 007h		;474f   ; el paso en la mitad
	ld hl,048b8h		;4751   ; ...la tabla 0x48B8 dice si se mueven 0xE38F (x) y 0xE38D
	add a,l			;4754   ; en la tabla 0x48B8
	ld l,a			;4755
	jr nc,L_4759		;4756
	inc h			;4758
L_4759:
	ld c,(hl)			;4759   ; sus bits
	bit 0,c		;475a   ; bit 0:
	jr z,L_4765		;475c
	ld hl,(0e38fh)		;475e   ; 0xE38F + DE
	add hl,de			;4761
	ld (0e38fh),hl		;4762
L_4765:
	bit 1,c		;4765   ; bit 1:
	jr z,L_4770		;4767
	ld hl,(0e38dh)		;4769   ; 0xE38D + DE
	add hl,de			;476c
	ld (0e38dh),hl		;476d
L_4770:
	jp formacion_cede		;4770   ; y el siguiente
reserva_vacia:		; Sin nave: los 2 x 2 nombres en blanco de la copia de 0xEF00
	push hl			;4773   ; la VRAM
	ld bc,00002h		;4774   ; 2 nombres
	ex de,hl			;4777   ; DE = la VRAM
	ld l,e			;4778   ; desde la copia del fondo
	ld h,0efh		;4779
	call 0005ch		;477b   ; BIOS LDIRVM - Block transfers to VRAM from memory
	pop hl			;477e
	ld de,00020h		;477f   ; la fila de abajo
	add hl,de			;4782
	ex de,hl			;4783
	ld l,e			;4784
	ld h,0efh		;4785
	ld bc,00002h		;4787   ; 2 nombres
	call 0005ch		;478a   ; BIOS LDIRVM - Block transfers to VRAM from memory
	jr L_473A		;478d   ; la siguiente
reserva_tocada:		; Jefe tocado (azul): 0x48D0, alternando dos dibujos
	ex de,hl			;478f   ; DE = la VRAM
	ld hl,048d0h		;4790   ; los dos dibujos del jefe tocado
	ld a,(0e053h)		;4793   ; cada 4 pasos...
	and 004h		;4796
	jr z,L_47AF		;4798   ; ...el primero
	inc hl			;479a   ; ...o el segundo
	inc hl			;479b
	inc hl			;479c
	inc hl			;479d
	jr L_47AF		;479e
reserva_jefe:		; Jefe: 0x48D8, alternando dos dibujos
	ex de,hl			;47a0   ; DE = la VRAM
	ld hl,048d8h		;47a1   ; los dos dibujos del jefe
	ld a,(0e053h)		;47a4   ; cada 4 pasos...
	and 004h		;47a7
	jr z,L_47AF		;47a9
	inc hl			;47ab   ; ...el segundo
	inc hl			;47ac
	inc hl			;47ad
	inc hl			;47ae
L_47AF:
	push hl			;47af   ; los nombres...
	push de			;47b0   ; ...y la VRAM
	ld bc,00002h		;47b1   ; 2 nombres arriba
	call 0005ch		;47b4   ; BIOS LDIRVM - Block transfers to VRAM from memory
	pop hl			;47b7   ; la fila de abajo
	ld bc,00020h		;47b8
	add hl,bc			;47bb
	ex de,hl			;47bc
	pop hl			;47bd   ; los nombres...
	inc hl			;47be   ; ...los 2 siguientes
	inc hl			;47bf
	ld c,002h		;47c0   ; 2 nombres abajo
	call 0005ch		;47c2   ; BIOS LDIRVM - Block transfers to VRAM from memory
	jp L_473A		;47c5   ; la siguiente
pinta_enemigo:		; Pinta un enemigo de la formacion en el patron que toca: ORea sus 16 bytes con los de 0xE800 y pone sus nombres
	ld a,(hl)			;47c8   ; la x
	exx			;47c9   ; a los registros de reserva
	sub 008h		;47ca   ; la x en la pantalla (menos 8, dando la vuelta en 0x60)
	cp 060h		;47cc   ; por encima de 0x60...
	jr c,L_47D2		;47ce
	sub 060h		;47d0   ; ...vuelve a empezar
L_47D2:
	ld b,a			;47d2   ; la columna de 8 en 8: los nombres de su sitio en 0xE8E8 a la fila del trozo
	push bc			;47d3   ; se guarda
	ld b,000h		;47d4
	srl a		;47d6   ; la columna: x / 8
	srl a		;47d8
	srl a		;47da
	ld c,a			;47dc
	ld hl,0e8d0h		;47dd   ; en la fila de nombres que se monta
	add hl,bc			;47e0
	ex de,hl			;47e1   ; DE = la de arriba
	ld hl,00018h		;47e2   ; los nombres que le tocan (+0x18)
	add hl,de			;47e5
	ld c,003h		;47e6   ; 3 nombres
	ldir		;47e8
	ld c,009h		;47ea   ; la fila de debajo
	ex de,hl			;47ec
	add hl,bc			;47ed
	ex de,hl			;47ee
	add hl,bc			;47ef
	ld c,003h		;47f0   ; 3 nombres
	ldir		;47f2
	ex af,af'			;47f4   ; fila de arriba: dibujos de 0xE900; abajo, de 0xEC00
	jr nc,L_47FD		;47f5   ; F': mariposa o abeja
	ex af,af'			;47f7
	ld hl,0e900h		;47f8   ; los dibujos de 0xE900
	jr L_4801		;47fb
L_47FD:
	ex af,af'			;47fd
	ld hl,0ec00h		;47fe   ; los de 0xEC00
L_4801:
	ld a,(0e052h)		;4801   ; en los pasos con el bit 1, el segundo dibujo (aletea): +0x180
	and 002h		;4804   ; el aleteo
	jr nz,L_480C		;4806   ; bit 1: el primer dibujo
	ld bc,00180h		;4808   ; si no, el segundo (+0x180)
	add hl,bc			;480b
L_480C:
	ld bc,(0e387h)		;480c   ; la columna del vaiven
	add hl,bc			;4810   ; + la columna
	ex de,hl			;4811   ; DE = el dibujo
	pop bc			;4812   ; B = la x
	ld a,b			;4813   ; el desplazamiento dentro del caracter (x and 7) x 48: el dibujo ya viene corrido de fabrica
	and 007h		;4814   ; x and 7: el corrimiento
	ld c,a			;4816   ; x 48
	add a,a			;4817
	add a,c			;4818
	add a,a			;4819
	add a,a			;481a
	add a,a			;481b
	add a,a			;481c
	jr nc,L_4820		;481d   ; (acarreo)
	inc d			;481f
L_4820:
	add a,e			;4820   ; + el dibujo
	ld e,a			;4821
	jr nc,L_4825		;4822
	inc d			;4824
L_4825:
	ld hl,0e800h		;4825   ; donde va en 0xE800
	ld a,b			;4828   ; la columna de 8 en 8...
	and 0f8h		;4829   ; ...x 2: 16 bytes por columna
	add a,a			;482b   ; en 0xE800
	add a,l			;482c
	ld l,a			;482d
	jr nc,L_4831		;482e
	inc h			;4830
L_4831:
	ld b,010h		;4831   ; 16 bytes ORados (dos enemigos pueden compartir caracter)
L_4833:
	ld a,(de)			;4833   ; el byte del dibujo...
	inc de			;4834
	or (hl)			;4835   ; ...sobre lo que hubiera
	ld (hl),a			;4836   ; a 0xE800
	inc hl			;4837
	djnz L_4833		;4838   ; 16 bytes
	ld c,020h		;483a   ; los 32 siguientes tal cual
	ex de,hl			;483c
	ldir		;483d
	exx			;483f   ; los registros de vuelta
	ret			;4840
formacion_sube:		; Fin del trozo: cede un cuadro y sube a la VRAM los 192 bytes de patrones de 0xE800 y los 12 + 12 nombres
	push ix		;4841   ; IX se guarda
	call cede		;4843   ; un cuadro
	pop ix		;4846
	ld e,(ix+003h)		;4848   ; la VRAM de los patrones
	ld d,(ix+004h)		;484b
	ld hl,0e800h		;484e   ; desde 0xE800
	ld bc,000c0h		;4851   ; 192 bytes
	call 0005ch		;4854   ; BIOS LDIRVM - Block transfers to VRAM from memory
	ld e,(ix+005h)		;4857   ; la VRAM de los nombres
	ld d,(ix+006h)		;485a
	ld hl,0e8d0h		;485d   ; desde 0xE8D0
	ld bc,0000ch		;4860   ; 12 de la fila de arriba
	push hl			;4863
	push de			;4864
	call 0005ch		;4865   ; BIOS LDIRVM - Block transfers to VRAM from memory
	pop hl			;4868   ; la fila de abajo
	ld bc,00020h		;4869
	add hl,bc			;486c
	ex de,hl			;486d   ; (DE)
	pop hl			;486e
	ld c,00ch		;486f   ; los 12 de abajo...
	add hl,bc			;4871   ; ...que van detras
	call 0005ch		;4872   ; BIOS LDIRVM - Block transfers to VRAM from memory
	jp formacion_cede		;4875   ; el trozo siguiente

; ----------------------------------------------------------------------
; DATOS trozos_formacion: 8 trozos de 8 bytes: [columna en 0xEF00][primer
;   patron][casilla en 0xE300][VRAM de patrones][VRAM de nombres][x]
;   0x4878..0x48b8  (64 bytes)
DATA_trozos_formacion:
	defb 081h,0a0h,005h,000h,005h,081h,018h,01fh,08dh,0b8h,00ah,0c0h,005h,08dh,018h,01fh	; 4878  ................
	defb 0c1h,0d0h,00fh,080h,006h,0c1h,018h,02fh,0cdh,0e8h,014h,040h,007h,0cdh,018h,02fh	; 4888  ......./...@.../
	defb 001h,0a0h,019h,000h,00dh,001h,019h,03fh,00dh,0b8h,01eh,0c0h,00dh,00dh,019h,03fh	; 4898  .......?.......?
	defb 041h,0d0h,023h,080h,00eh,041h,019h,04fh,04dh,0e8h,028h,040h,00fh,04dh,019h,04fh	; 48a8  A.#..A.OM.(@.M.O

; ----------------------------------------------------------------------
; DATOS vaiven: Por cada paso del vaiven: bit 0 = mover 0xE38F, bit 1 = mover
;   0xE38D
;   0x48b8..0x48c0  (8 bytes)
DATA_vaiven:
	defb 000h,001h,003h,001h,003h,000h,003h,001h	; 48b8  ........

; ----------------------------------------------------------------------
; DATOS vaiven_filas: Las columnas que se mueven en cada paso, filas pares
;   (0x48C0) e impares (0x48C8): un bit por columna
;   0x48c0..0x48d0  (16 bytes)
DATA_vaiven_filas:
	defb 070h,060h,058h,060h,074h,048h,070h,060h,01ch,00ch,034h,00ch,05ch,024h,01ch,00ch	; 48c0  p`X`tHp`..4.\$..

; ----------------------------------------------------------------------
; DATOS nombres_reserva: Los 2 x 2 nombres de la nave de reserva, jefe tocado
;   (0x48D0) y jefe (0x48D8), dos dibujos cada uno
;   0x48d0..0x48e0  (16 bytes)
DATA_nombres_reserva:
	defb 090h,092h,091h,093h,094h,096h,095h,097h,098h,09ah,099h,09bh,09ch,09eh,09dh,09fh	; 48d0  ................

; ======================================================================
; CODIGO 0x48e0..0x4b13  (563 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== TAREA 7: QUIEN BAJA A ATACAR Y QUIEN ENTRA =====
; ----------------------------------------------------------------------
ataques_cede:		; Cede el cuadro y vuelve a empezar
	call cede		;48e0   ; un cuadro
ataques:		; Tarea 7: saca enemigos de la formacion para que bajen (jefes con escolta, mariposas, abejas) y, entre fases, mete las oleadas de entrada
	ld a,(0e018h)		;48e3   ; 0xE018: parado mientras la nave reaparece
	and a			;48e6   ; reapareciendo:
	jr nz,ataques_cede		;48e7   ; no ataca nadie
	ld a,(0e00dh)		;48e9   ; 0xE00D impar: la formacion esta entrando (0x4B70)
	and 001h		;48ec   ; bit 0:
	jp nz,oleada		;48ee   ; a la entrada
	ld hl,0e096h		;48f1   ; 0xE096 = 1: en esta fase un enemigo se transforma en tres...
	ld a,(hl)			;48f4   ; 0xE096...
	dec a			;48f5   ; ...vale 1?
	jp nz,ataque_jefe		;48f6   ; no: los jefes
	ld a,(0e010h)		;48f9   ; ...con 5 a 10 enemigos vivos (0xE010)
	sub 005h		;48fc   ; los vivos - 5...
	cp 006h		;48fe   ; ...entre 0 y 5?
	jp nc,ataque_jefe		;4900   ; no: los jefes
	inc (hl)			;4903   ; 0xE096 = 2: una sola vez
	ld hl,0e32ch		;4904   ; la casilla mas alta ocupada de las 40 (0xE305-0xE32C)
	ld b,028h		;4907   ; 40 casillas, desde 0xE32C hacia atras
L_4909:
	ld a,(hl)			;4909   ; ocupada?
	and a			;490a
	jr nz,L_4917		;490b   ; si
	dec l			;490d   ; la anterior
	djnz L_4909		;490e   ; las 40
	inc a			;4910   ; ninguna (A = 0 + 1):...
	ld (0e096h),a		;4911   ; ...0xE096 vuelve a 1
	jp ataque_jefe		;4914   ; y a los jefes
L_4917:
	ld a,001h		;4917   ; el sonido de la transformacion (voz 14)
	ld (0e200h),a		;4919   ; 0xE200 = 1
	ld b,l			;491c   ; B = la casilla
	ld (hl),000h		;491d   ; la casilla queda vacia
	ld c,003h		;491f   ; la fila de la casilla: 3 + casilla / 5
	ld a,b			;4921   ; la casilla...
L_4922:
	sub 005h		;4922   ; ...de 5 en 5...
	jr c,L_4929		;4924   ; ...hasta pasarse
	inc c			;4926   ; una fila mas
	jr L_4922		;4927
L_4929:
	call nuevo_volador		;4929   ; la saca a volar; su objeto lleva el tipo 5 y la ruta de 0xE098
	ld b,(hl)			;492c   ; B = el color de su sprite
	ld a,l			;492d   ; del byte del sprite...
	and 03ch		;492e   ; ...el numero de objeto x 4...
	add a,a			;4930   ; ...x 16:...
	add a,a			;4931
	ld l,a			;4932   ; ...su objeto
	ld h,0e4h		;4933   ; en 0xE4xx
	ld (hl),005h		;4935   ; +0 = 5: el que se transforma
	inc l			;4937   ; +2
	inc l			;4938
	ld de,(0e098h)		;4939   ; la ruta de la transformacion
	ld (hl),e			;493d   ; +2
	inc l			;493e
	ld (hl),d			;493f   ; +3
	ld a,l			;4940
	add a,008h		;4941   ; +3 + 8...
	ld l,a			;4943
	ld (hl),000h		;4944   ; ...+11 = 0: sin balas
	inc l			;4946
	ld (hl),b			;4947   ; +12 = el color
ataque_jefe:		; Cada 0xE082 cuadros, con sitio libre (menos de 0xE08A volando), un jefe baja con hasta dos escoltas
	ld a,(0e014h)		;4948   ; 0xE014: los jefes pueden atacar
	and a			;494b   ; no pueden:
	jp z,ataque_mariposa_abeja		;494c   ; mariposas y abejas
	ld a,(0e08ch)		;494f   ; 0xE08C: ocupado con el rayo
	and a			;4952   ; con el rayo:
	jp nz,ataque_mariposa_abeja		;4953   ; mariposas y abejas
	ld hl,0e4d7h		;4956   ; los que vuelan
	ld a,(0e08ah)		;4959   ; el tope - 1...
	dec a			;495c
	cp (hl)			;495d   ; ...menor que los que vuelan?
	jp c,ataque_mariposa_abeja		;495e   ; lleno
	ld hl,0e08eh		;4961   ; la cuenta de los jefes
	inc (hl)			;4964   ; un cuadro mas
	ld a,(0e082h)		;4965   ; el ritmo - 1...
	dec a			;4968
	cp (hl)			;4969   ; ...aun no llega?
	jp nc,ataque_mariposa_abeja		;496a   ; no toca
	ld (hl),000h		;496d   ; la cuenta a 0
	call azar		;496f   ; un jefe vivo de los 4 (0xE300-0xE303), empezando por uno al azar
	and 003h		;4972   ; uno de los 4 al azar
	ld h,0e3h		;4974   ; en 0xE300-0xE303
	ld l,a			;4976
L_4977:
	ld a,(hl)			;4977   ; vivo?
	and a			;4978
	jr nz,L_4984		;4979   ; si
	dec l			;497b   ; el anterior
	jp p,L_4977		;497c   ; hasta el 0
	ld l,003h		;497f   ; y vuelta por el 3
	jp L_4977		;4981
L_4984:
	push af			;4984   ; su estado
	push hl			;4985   ; y su casilla
	ld hl,0e091h		;4986   ; 0xE091: uno si, uno no, por cada lado (en la fase 0 siempre por el mismo)
	ld a,(hl)			;4989   ; la cuenta...
	inc (hl)			;498a   ; ...mas uno
	pop hl			;498b   ; la casilla
	ld c,l			;498c   ; C = la casilla (0-3)
	and 001h		;498d   ; par o impar:...
	ld b,a			;498f   ; ...B = la ruta
	ld a,(0e028h)		;4990   ; la fase
	and a			;4993
	jr z,L_4998		;4994   ; fase 0: la que toque
	ld b,000h		;4996   ; otra: siempre la primera
L_4998:
	push bc			;4998   ; la ruta y la casilla, guardadas
	ld a,b			;4999   ; la ruta de bajada: 0x4B13, dos rutas
	add a,a			;499a   ; x 2
	ld b,l			;499b   ; B = la casilla
	ld hl,04b13h		;499c   ; las dos rutas
	add a,l			;499f   ; + ruta x 2
	ld l,a			;49a0
	jr nc,L_49A4		;49a1
	inc h			;49a3
L_49A4:
	ld a,(hl)			;49a4   ; la ruta...
	inc hl			;49a5
	ld h,(hl)			;49a6
	ld l,a			;49a7
	ex de,hl			;49a8   ; ...en DE
	ld a,b			;49a9   ; el jefe solo (tipo 4) o, tocado o no, escoge uno de los dos dibujos
	and a			;49aa   ; la casilla 0...
	jr z,L_49B6		;49ab   ; ...va por la izquierda (A = 0)
	cp 003h		;49ad   ; la 3...
	jr z,L_49B4		;49af   ; ...por la derecha (A = 1)
	call azar		;49b1   ; las del medio, al azar
L_49B4:
	and 001h		;49b4   ; el lado
L_49B6:
	ld c,a			;49b6   ; C = el lado
	add a,004h		;49b7   ; + 4: la fila de su tipo
	ex af,af'			;49b9   ; a A'
	push de			;49ba   ; la ruta, guardada
	call nuevo_volador		;49bb   ; lo saca a volar
	ld a,l			;49be   ; el byte del sprite...
	and 03ch		;49bf   ; ...el objeto x 4...
	add a,a			;49c1   ; ...x 16...
	add a,a			;49c2
	add a,00ch		;49c3   ; ...+12
	ld (0e030h),a		;49c5   ; apuntado en 0xE030
	pop de			;49c8   ; la ruta
	pop bc			;49c9   ; la ruta y la casilla
	pop af			;49ca   ; el estado del jefe
	dec a			;49cb   ; el jefe ya tocado baja solo, sin escolta
	jr z,L_49D0		;49cc   ; 1: entero
	ld (hl),004h		;49ce   ; tocado: +12 = 4
L_49D0:
	dec b			;49d0   ; B = 1 (ruta 0)...
	jp z,ataque_mariposa_abeja		;49d1   ; ...sin escolta
	ld a,c			;49d4   ; los dos de escolta: mariposas de las casillas de debajo (0xE307 + columna)
	add a,007h		;49d5   ; 0xE307 + C...
	ld l,a			;49d7   ; ...la casilla de debajo
	ld h,0e3h		;49d8   ; en 0xE3xx
	ld b,003h		;49da   ; 3 casillas
	ld c,002h		;49dc   ; hasta 2 de escolta
L_49DE:
	ld a,(hl)			;49de   ; ocupada?
	and a			;49df
	jr z,L_49F2		;49e0   ; no: la siguiente
	push bc			;49e2   ; se guardan...
	push de			;49e3
	push hl			;49e4
	ld b,l			;49e5   ; B = la casilla
	ex af,af'			;49e6   ; A'...
	ld c,a			;49e7   ; ...C = la fila
	ex af,af'			;49e8
	call nuevo_volador		;49e9   ; a volar con la ruta del jefe
	pop hl			;49ec   ; ...y se recuperan
	pop de			;49ed
	pop bc			;49ee
	dec c			;49ef   ; una menos
	jr z,L_49F5		;49f0   ; ya van dos
L_49F2:
	inc l			;49f2   ; la siguiente
	djnz L_49DE		;49f3   ; las 3
L_49F5:
	ld a,(0e030h)		;49f5   ; el jefe apunta cuantos lleva de escolta
	ld l,a			;49f8   ; el jefe +12
	ld h,0e4h		;49f9
	ld a,c			;49fb   ; lo que falta...
	neg		;49fc   ; ...en negativo...
	add a,002h		;49fe   ; ...+ 2:...
	ld (hl),a			;4a00   ; ...los de escolta
ataque_mariposa_abeja:		; En los cuadros impares baja una mariposa (cada 0xE088), en los pares una abeja (cada 0xE086)
	ld a,(0e009h)		;4a01   ; el cuadro
	and 001h		;4a04   ; par:...
	jp z,L_4A46		;4a06   ; ...una abeja
	ld a,(0e015h)		;4a09   ; las mariposas pueden?
	and a			;4a0c
	jp z,ataques_cede		;4a0d   ; no: nada
	ld hl,0e08fh		;4a10   ; la cuenta de las mariposas
	inc (hl)			;4a13   ; un cuadro mas
	ld a,(0e088h)		;4a14   ; el ritmo...
	cp (hl)			;4a17   ; ...pasado?
	jp nc,ataques_cede		;4a18   ; aun no
	ld (hl),000h		;4a1b   ; la cuenta a 0
	call azar		;4a1d   ; la mariposa: buscando hacia la derecha desde 0xE30F, o hacia la izquierda desde 0xE318
	ld h,0e3h		;4a20   ; en 0xE3xx
	and 002h		;4a22   ; bit 1 al azar:...
	jr z,L_4A36		;4a24   ; ...a 0, hacia la izquierda
	ld l,00fh		;4a26   ; desde 0xE30F
L_4A28:
	ld a,(hl)			;4a28   ; ocupada?
	and a			;4a29
	jr nz,L_4A3F		;4a2a   ; si: esa
	inc l			;4a2c   ; la siguiente
	ld a,l			;4a2d
	cp 019h		;4a2e   ; hasta 0xE318
	jr c,L_4A28		;4a30   ; dentro
	ld l,005h		;4a32   ; y vuelta a 0xE305
	jr L_4A28		;4a34   ; sigue
L_4A36:
	ld l,018h		;4a36   ; desde 0xE318
L_4A38:
	ld a,(hl)			;4a38   ; ocupada?
	and a			;4a39
	jr nz,L_4A3F		;4a3a   ; si: esa
	dec l			;4a3c   ; la anterior
	jr L_4A38		;4a3d   ; sigue
L_4A3F:
	ld b,l			;4a3f   ; B = la casilla
	call lanza_casilla		;4a40   ; a volar
	jp ataques_cede		;4a43   ; y el siguiente cuadro
L_4A46:
	ld a,(0e016h)		;4a46   ; la abeja: entre 0xE319 y 0xE32C, por un lado o por el otro al azar
	and a			;4a49   ; las abejas pueden?
	jp z,ataques_cede		;4a4a   ; no: nada
	ld hl,0e090h		;4a4d   ; la cuenta de las abejas
	inc (hl)			;4a50   ; un cuadro mas
	ld a,(0e086h)		;4a51   ; el ritmo...
	cp (hl)			;4a54   ; ...pasado?
	jp nc,ataques_cede		;4a55   ; aun no
	ld (hl),000h		;4a58   ; la cuenta a 0
	call azar		;4a5a   ; al azar
	ld h,0e3h		;4a5d   ; en 0xE3xx
	bit 1,a		;4a5f   ; bit 1:...
	jr z,L_4A67		;4a61   ; ...a 0, desde 0xE323
	ld l,019h		;4a63   ; a 1, desde 0xE319
	jr L_4A69		;4a65   ; sigue
L_4A67:
	ld l,023h		;4a67   ; desde 0xE323
L_4A69:
	and 080h		;4a69   ; bit 7:...
	jr z,L_4A7F		;4a6b   ; ...a 0, hacia atras
L_4A6D:
	ld a,(hl)			;4a6d   ; ocupada?
	and a			;4a6e
	jr nz,L_4A89		;4a6f   ; si: esa
	inc l			;4a71   ; la siguiente
	ld a,l			;4a72
	cp 02dh		;4a73   ; hasta 0xE32C
	jr c,L_4A6D		;4a75   ; dentro
	ld l,019h		;4a77   ; y vuelta a 0xE319
	jr L_4A6D		;4a79   ; sigue
L_4A7B:
	ld a,(hl)			;4a7b   ; ocupada?
	and a			;4a7c
	jr nz,L_4A89		;4a7d   ; si: esa
L_4A7F:
	dec l			;4a7f   ; la anterior
	ld a,l			;4a80
	cp 019h		;4a81   ; desde 0xE319...
	jr nc,L_4A7B		;4a83   ; ...dentro
	ld l,02ch		;4a85   ; y vuelta a 0xE32C
	jr L_4A7B		;4a87   ; sigue
L_4A89:
	ld b,l			;4a89   ; B = la casilla
	call lanza_casilla		;4a8a   ; a volar
	jp ataques_cede		;4a8d   ; y el siguiente cuadro
lanza_casilla:		; Saca a volar el enemigo de la casilla B: la fila sale de B / 5; filas de 3-7 con la ruta 0x8BEC, mas abajo 0x8BC8
	ld c,003h		;4a90   ; C = 3...
	ld a,b			;4a92   ; ...+ casilla / 5
L_4A93:
	sub 005h		;4a93   ; de 5 en 5
	jr c,L_4A9A		;4a95   ; hasta pasarse
	inc c			;4a97   ; una fila mas
	jr L_4A93		;4a98
L_4A9A:
	ld a,c			;4a9a   ; la fila
	cp 008h		;4a9b   ; 8 o mas: abajo
	jr nc,L_4AA4		;4a9d   ; abeja
	ld de,08bech		;4a9f   ; la ruta de las mariposas
	jr L_4AA7		;4aa2   ; sigue
L_4AA4:
	ld de,08bc8h		;4aa4   ; la de las abejas
L_4AA7:
	ld hl,0e4d7h		;4aa7   ; no si ya vuelan 0xE08A
	ld a,(0e08ah)		;4aaa   ; el tope - 1...
	dec a			;4aad
	cp (hl)			;4aae   ; ...menor que los que vuelan?
	ret c			;4aaf   ; lleno: nada
nuevo_volador:		; Busca un hueco de 16 bytes en 0xE400 y pone el enemigo: tipo, ruta DE, casilla B, sentido; y su color en la tabla de sprites
	ld hl,0e4d7h		;4ab0   ; uno mas volando (0xE4D7)
	inc (hl)			;4ab3   ; uno mas
	ld hl,0e400h		;4ab4   ; el primer objeto libre (+0 = 0)
L_4AB7:
	ld a,(hl)			;4ab7   ; libre?
	and a			;4ab8
	jp z,L_4AC2		;4ab9   ; si
	ld a,l			;4abc   ; el siguiente:...
	add a,010h		;4abd   ; ...16 bytes mas alla
	ld l,a			;4abf
	jr L_4AB7		;4ac0   ; sigue
L_4AC2:
	xor a			;4ac2   ; +0: el tipo (C / 4 + 2): 2 jefe, 3 mariposa, 4 abeja
	srl c		;4ac3   ; bit 0 de la fila...
	rra			;4ac5   ; +4 bit 7: el lado (la columna par o impar va al reves)
	srl c		;4ac6   ; ...la fila / 4...
	inc c			;4ac8   ; ...+ 2:...
	inc c			;4ac9
	ld (hl),c			;4aca   ; ...+0 = el tipo
	inc l			;4acb   ; +1
	ld (hl),000h		;4acc   ; = 0: el contador de pasos
	inc l			;4ace   ; +2/+3: la ruta
	ld (hl),e			;4acf   ; +2
	inc l			;4ad0   ; +3
	ld (hl),d			;4ad1
	inc l			;4ad2   ; +4
	ld (hl),a			;4ad3   ; = el lado (bit 7)
	inc l			;4ad4   ; +5
	inc l			;4ad5   ; +6
	inc l			;4ad6   ; +7
	xor a			;4ad7   ; A = 0
	ld (hl),a			;4ad8   ; +7 = 0
	inc l			;4ad9   ; +8
	ld (hl),a			;4ada   ; = 0
	inc l			;4adb   ; +9
	ld (hl),b			;4adc   ; +9: la casilla de la formacion de donde sale
	inc l			;4add   ; +10
	ld (hl),a			;4ade   ; = 0: sin repeticiones
	inc l			;4adf   ; +11
	ld a,(0e093h)		;4ae0   ; +11: las balas que puede disparar (0xE093)
	ld (hl),a			;4ae3   ; = las balas
	inc l			;4ae4   ; +12...
	ld (hl),000h		;4ae5   ; ...= 0
	inc l			;4ae7   ; +13...
	ld (hl),000h		;4ae8   ; ...= 0
	ld de,0e012h		;4aea   ; uno menos en la fila (0xE012 + tipo)
	ld a,c			;4aed   ; + el tipo...
	add a,e			;4aee
	ld e,a			;4aef   ; ...0xE012 + tipo
	jr nc,L_4AF3		;4af0
	inc d			;4af2
L_4AF3:
	ld a,(de)			;4af3   ; los que quedan en la fila...
	dec a			;4af4   ; ...uno menos
	ld (de),a			;4af5
	ld a,l			;4af6   ; en la tabla de sprites: patron y color del tipo (0xE058)
	ld hl,0e782h		;4af7   ; el sprite: 0xE782 (+2, el patron)...
	and 0f0h		;4afa   ; ...+ el objeto / 4
	rrca			;4afc
	rrca			;4afd
	add a,l			;4afe
	ld l,a			;4aff
	dec c			;4b00   ; el tipo - 1...
	ld a,c			;4b01   ; ...x 32:...
	rrca			;4b02
	rrca			;4b03
	rrca			;4b04
	ld (hl),a			;4b05   ; ...el patron
	inc l			;4b06   ; +3
	ld de,0e058h		;4b07   ; los colores
	ld a,c			;4b0a   ; + tipo - 1
	add a,e			;4b0b
	ld e,a			;4b0c
	jr nc,L_4B10		;4b0d
	inc d			;4b0f
L_4B10:
	ld a,(de)			;4b10   ; el color del tipo...
	ld (hl),a			;4b11   ; ...+3
	ret			;4b12

; ----------------------------------------------------------------------
; DATOS rutas_jefe: Dos rutas de bajada del jefe: 0x8C2E y 0x8C18
;   0x4b13..0x4b17  (4 bytes)
DATA_rutas_jefe:
	defb 02eh,08ch,018h,08ch	; 4b13

; ======================================================================
; CODIGO 0x4b17..0x4c36  (287 bytes)
; ======================================================================


oleadas_fin:		; Fin de las oleadas: 0xE00D = 0 y empieza a atacar
	xor a			;4b17   ; 0xE00D = 0:...
	ld (0e00dh),a		;4b18   ; ...ya no entran
	ld a,003h		;4b1b   ; 0xE0A9 = 3
	ld (0e0a9h),a		;4b1d
	jp ataques_cede		;4b20   ; y el siguiente cuadro
oleada_siguiente:		; Termina una oleada cuando ya no vuela nadie: la siguiente (0xFC repite el grupo, 0xFE acaba)
	ld a,(0e4d7h)		;4b23   ; vuela alguien?
	and a			;4b26
	jp nz,ataques_cede		;4b27   ; si: a esperar
	inc hl			;4b2a   ; el byte de despues del 0xFF
	ld a,(hl)			;4b2b
	cp 0feh		;4b2c   ; 0xFE:...
	jr z,oleadas_fin		;4b2e   ; ...se acabo
	cp 0fch		;4b30   ; 0xFC:...
	jr z,L_4B3E		;4b32   ; ...el mismo grupo de rutas
	ld hl,(0e4d0h)		;4b34   ; 6 bytes por oleada
	ld de,00006h		;4b37   ; la oleada siguiente...
	add hl,de			;4b3a
	ld (0e4d0h),hl		;4b3b   ; ...en 0xE4D0
L_4B3E:
	ld hl,0e400h		;4b3e   ; los objetos desde 0xE400
	ld (0e4d2h),hl		;4b41   ; en 0xE4D2
	and 001h		;4b44   ; el bit 0 del byte...
	ld b,a			;4b46   ; ...B = el grupo
	ld a,(0e4d5h)		;4b47   ; cuantos enemigos de mas entran en esta oleada: tabla 0x4CAE segun la fase (0xE4D5) y el grupo
	ld de,04caeh		;4b4a   ; la tabla de los de mas
	add a,a			;4b4d   ; x 2...
	add a,b			;4b4e   ; ...+ el grupo
	add a,e			;4b4f
	ld e,a			;4b50
	jr nc,L_4B54		;4b51
	inc d			;4b53
L_4B54:
	ld a,(de)			;4b54   ; cuantos...
	ld (0e4d6h),a		;4b55   ; ...en 0xE4D6
	ld de,0e4d8h		;4b58   ; las rutas de entrada de los dos grupos (izquierda/derecha)
	ld hl,(0e4d0h)		;4b5b   ; la oleada
	ld a,(hl)			;4b5e   ; cada cuantos sale uno, lado 1...
	ld (de),a			;4b5f
	inc hl			;4b60
	inc de			;4b61
	ld a,(hl)			;4b62   ; ...y lado 2
	ld (de),a			;4b63
	inc hl			;4b64
	ld (0e4d0h),hl		;4b65   ; la oleada avanza 2 bytes
	exx			;4b68   ; HL' = 0xE4D4:...
	inc (hl)			;4b69   ; ...la posicion salta el 0xFF...
	inc (hl)			;4b6a   ; ...y el byte de despues
	ld a,008h		;4b6b   ; 0xE0A9 = 8: los de la oleada
	ld (0e0a9h),a		;4b6d
oleada:		; La entrada: cada cierto tiempo sale el siguiente de la lista de 0xE09E (0xFF = fin de la oleada; 0xE0-0xE7 = el del rayo; 0xE8 = nave capturada)
	ld hl,0e4d4h		;4b70   ; la posicion en la lista
	ld a,(hl)			;4b73
	exx			;4b74   ; HL' = 0xE4D4
	ld b,a			;4b75   ; B = la posicion
	ld hl,(0e09eh)		;4b76   ; la lista
	add a,l			;4b79   ; + la posicion
	ld l,a			;4b7a
	jr nc,L_4B7E		;4b7b
	inc h			;4b7d
L_4B7E:
	ld a,(hl)			;4b7e   ; el byte
	cp 0ffh		;4b7f   ; 0xFF:...
	jr z,oleada_siguiente		;4b81   ; ...fin de la oleada
	ld c,a			;4b83   ; C = el byte
	ld a,b			;4b84   ; dos listas, una por lado: el byte 0 o 1 de 0xE4D8 dice cada cuantos cuadros sale uno
	and 001h		;4b85   ; posicion par o impar:...
	ld de,0e4d8h		;4b87   ; ...el byte 0 o 1 de 0xE4D8
	add a,e			;4b8a
	ld e,a			;4b8b
	ld a,(de)			;4b8c   ; cada cuantos...
	ld b,a			;4b8d   ; ...en B
	ld de,0e4dch		;4b8e   ; la cuenta
	ld a,(de)			;4b91
	cp b			;4b92   ; llegado?
	jr nc,L_4B9A		;4b93   ; si
	inc a			;4b95   ; un cuadro mas
	ld (de),a			;4b96
	jp ataques_cede		;4b97   ; y el siguiente cuadro
L_4B9A:
	xor a			;4b9a   ; la cuenta a 0
	ld (de),a			;4b9b
L_4B9C:
	exx			;4b9c   ; HL':...
	inc (hl)			;4b9d   ; ...la posicion + 1
	exx			;4b9e
	ld a,(hl)			;4b9f   ; el byte
	ld b,a			;4ba0   ; en B
	inc hl			;4ba1   ; (HL avanza)
	cp 0e8h		;4ba2   ; 0xE8 o mas: la nave capturada entra con el jefe (0xE0A8)
	jr nc,L_4BBB		;4ba4   ; 0xE8 o mas
	cp 0e0h		;4ba6   ; 0xE0-0xE7: un enemigo de mas: entra solo mientras queden en 0xE4D6; bits 0-1 = el tipo
	jr c,L_4BD4		;4ba8   ; menos de 0xE0: uno de la formacion
	ld de,0e4d6h		;4baa   ; los de mas que quedan
	ld a,(de)			;4bad
	dec a			;4bae   ; uno menos...
	jp m,L_4B9C		;4baf   ; ...no quedan: el siguiente de la lista
	ld (de),a			;4bb2   ; apuntado
	ld a,b			;4bb3   ; bits 0-1...
	and 003h		;4bb4
	ld c,a			;4bb6   ; ...C = el tipo
	ld b,0ffh		;4bb7   ; B = 0xFF: sin casilla
	jr oleada_pon		;4bb9   ; a ponerlo
L_4BBB:
	ld de,0e0a8h		;4bbb   ; la espera de la nave capturada
	ld a,(de)			;4bbe
	dec a			;4bbf   ; menos uno...
	jp nz,oleada		;4bc0   ; ...aun no: esperar
	ld (de),a			;4bc3   ; 0xE0A8 = 0
	inc a			;4bc4   ; 1:...
	ld (0e0a5h),a		;4bc5   ; ...0xE0A5 = 1: 13 objetos
	ld hl,0e4c0h		;4bc8   ; su objeto, el 13 (0xE4C0)
	ld (0e4d2h),hl		;4bcb
	ld c,0ffh		;4bce   ; C = 0xFF: tipo 1, la nave capturada
	ld b,004h		;4bd0   ; casilla 4
	jr oleada_pon		;4bd2   ; a ponerlo
L_4BD4:
	ld a,b			;4bd4   ; otro: bits 6-7 = el tipo, 0-5 = la casilla de la formacion
	rlca			;4bd5   ; los bits 6-7...
	rlca			;4bd6
	and 003h		;4bd7   ; ...abajo:...
	ld c,a			;4bd9   ; ...C = el tipo
	ld a,b			;4bda   ; los bits 0-5...
	and 03fh		;4bdb
	ld b,a			;4bdd   ; ...B = la casilla
oleada_pon:		; El objeto de la entrada: tipo, ruta de la oleada, casilla, y su color en la tabla de sprites
	ld hl,0e4d7h		;4bde   ; uno mas volando
	inc (hl)			;4be1
	ld hl,(0e4d2h)		;4be2   ; el objeto que toca
	ld a,c			;4be5   ; el tipo...
	inc a			;4be6   ; ...+ 2...
	inc a			;4be7
	ld (hl),a			;4be8   ; ...en +0
	inc l			;4be9   ; +1...
	ld (hl),000h		;4bea   ; ...= 0
	inc l			;4bec   ; +2
	ld de,(0e4d0h)		;4bed   ; la oleada
	ld a,(0e4d4h)		;4bf1   ; la posicion:...
	rra			;4bf4   ; ...impar...
	jr nc,L_4BFA		;4bf5   ; ...no: el lado 1
	inc de			;4bf7   ; si: el lado 2, 3 bytes mas alla
	inc de			;4bf8
	inc de			;4bf9
L_4BFA:
	ld a,(de)			;4bfa   ; la ruta...
	inc de			;4bfb
	ld (hl),a			;4bfc   ; ...+2
	inc l			;4bfd
	ld a,(de)			;4bfe
	inc de			;4bff
	ld (hl),a			;4c00   ; +3
	inc l			;4c01
	ld a,(de)			;4c02   ; el lado...
	ld (hl),a			;4c03   ; ...+4
	inc l			;4c04   ; +5
	inc l			;4c05   ; +6
	inc l			;4c06   ; +7
	xor a			;4c07   ; A = 0
	ld (hl),a			;4c08   ; +7 = 0
	inc l			;4c09
	ld (hl),a			;4c0a   ; +8 = 0
	inc l			;4c0b
	ld (hl),b			;4c0c   ; +9 = la casilla
	inc l			;4c0d
	ld (hl),a			;4c0e   ; +10 = 0
	inc l			;4c0f
	ld (hl),001h		;4c10   ; +11 = 1 bala
	inc l			;4c12
	ld (hl),000h		;4c13   ; +12 = 0
	inc l			;4c15
	ld (hl),000h		;4c16   ; +13 = 0
	inc l			;4c18
	inc l			;4c19
	inc l			;4c1a
	ld (0e4d2h),hl		;4c1b   ; el objeto siguiente, para el proximo
	ld a,l			;4c1e   ; el objeto siguiente / 4...
	rrca			;4c1f
	rrca			;4c20
	dec a			;4c21   ; ...- 1: el byte +3 del sprite de este
	ld hl,0e780h		;4c22   ; en 0xE780
	add a,l			;4c25
	ld l,a			;4c26
	ld de,0e058h		;4c27   ; los colores
	ld a,c			;4c2a   ; tipo...
	inc a			;4c2b   ; ...+ 1:...
	add a,e			;4c2c   ; ...0xE058 + tipo - 1
	ld e,a			;4c2d
	jr nc,L_4C31		;4c2e
	inc d			;4c30
L_4C31:
	ld a,(de)			;4c31   ; el color
	ld (hl),a			;4c32   ; al sprite
	jp oleada		;4c33   ; y el siguiente de la lista

; ----------------------------------------------------------------------
; DATOS rutas_oleada: 3 juegos (0x5C07) de 5 oleadas de 8 bytes: cada cuantos
;   cuadros sale uno de cada grupo, y para cada grupo la ruta de entrada y su
;   lado
;   0x4c36..0x4cae  (120 bytes)
DATA_rutas_oleada:
	defb 008h,000h,0c7h,05fh,000h,0c7h,05fh,080h,008h,000h,0b0h,05fh,080h,0b0h,05fh,000h	; 4c36  ..._.._...._.._.
	defb 008h,000h,0b0h,05fh,080h,0b0h,05fh,000h,008h,000h,0c7h,05fh,000h,0c7h,05fh,080h	; 4c46  ..._.._...._.._.
	defb 008h,000h,0c7h,05fh,000h,0c7h,05fh,080h,008h,000h,0c7h,05fh,000h,0c7h,05fh,080h	; 4c56  ..._.._...._.._.
	defb 008h,008h,0b0h,05fh,000h,0b0h,05fh,000h,008h,008h,0b0h,05fh,080h,0b0h,05fh,080h	; 4c66  ..._.._...._.._.
	defb 008h,008h,0c7h,05fh,080h,0c7h,05fh,080h,008h,008h,0c7h,05fh,000h,0c7h,05fh,000h	; 4c76  ..._.._...._.._.
	defb 008h,000h,0c7h,05fh,000h,0c7h,05fh,080h,008h,000h,09ch,05fh,000h,0b0h,05fh,000h	; 4c86  ..._.._...._.._.
	defb 008h,000h,09ch,05fh,080h,0b0h,05fh,080h,008h,000h,0c7h,05fh,080h,0dbh,05fh,080h	; 4c96  ..._.._...._.._.
	defb 008h,000h,0dbh,05fh,000h,0c7h,05fh,000h	; 4ca6  ..._.._.

; ----------------------------------------------------------------------
; DATOS de_mas: Cuantos enemigos de mas (los 0xE0-0xE7 de las listas) entran
;   por oleada: 0, 0, 2, 0, 2, 2, 4, 2, 4, 4 (0xE4D5 x 2 + grupo)
;   0x4cae..0x4cb8  (10 bytes)
DATA_de_mas:
	defb 000h,000h,002h,000h,002h,002h,004h,002h,004h,004h	; 4cae  ..........

; ----------------------------------------------------------------------
; DATOS listas_entrada: Las listas de entrada de las fases normales (0xE09E):
;   casilla y tipo de cada enemigo, 0xE0-0xE7 los de mas, 0xE8 la nave
;   capturada; 0xFF fin de grupo, 0xFC/0xFE fin
;   0x4cb8..0x4d01  (73 bytes)
DATA_listas_entrada:
	defb 0ffh,0fch,09dh,049h,09eh,04ah,0e2h,0e1h,0a7h,053h,0e2h,0e1h,0a8h,054h,0ffh,0f1h	; 4cb8  ...I.J...S...T..
	defb 000h,048h,0e0h,0e1h,001h,04bh,002h,052h,0e0h,0e1h,003h,055h,0ffh,0f1h,047h,04ch	; 4cc8  .H...K.R...U..GL
	defb 0e1h,0e1h,046h,04dh,051h,056h,0e1h,0e1h,050h,057h,0ffh,0f0h,0e2h,0e2h,09ch,09fh	; 4cd8  ..FMQV..PW......
	defb 09bh,0a0h,0e2h,0e2h,0a6h,0a9h,0a5h,0aah,0ffh,0f0h,09ah,0a1h,099h,0a2h,0a4h,0abh	; 4ce8  ................
	defb 0e2h,0e2h,0e2h,0e2h,0a3h,0ach,0e8h,0ffh,0feh	; 4cf8  .........

; ======================================================================
; CODIGO 0x4d01..0x4d57  (86 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== TAREA 2: LOS QUE VUELAN =====
; ----------------------------------------------------------------------
vuelo_cede:		; Cede el cuadro y vuelve a empezar
	call cede		;4d01   ; un cuadro
vuelo:		; Tarea 2: mueve los 12 objetos de 0xE400 (13 con la nave capturada volando, 0xE0A5: el 13 es 0xE4C0) y su sprite de 0xE780
	ld hl,0e400h		;4d04   ; los objetos
	ld ix,0e780h		;4d07   ; sus sprites
	ld b,00ch		;4d0b   ; 12
	ld a,(0e0a5h)		;4d0d   ; con la nave capturada volando...
	and a			;4d10
	jr z,L_4D14		;4d11   ; no
	inc b			;4d13   ; ...13
L_4D14:
	push bc			;4d14   ; cada objeto de 16 bytes y su sprite de 4
	push hl			;4d15
	call vuela_uno		;4d16   ; mueve uno
	ld bc,00004h		;4d19   ; el sprite siguiente
	add ix,bc		;4d1c
	pop hl			;4d1e
	ld c,010h		;4d1f   ; el objeto siguiente, 16 bytes mas alla
	add hl,bc			;4d21
	pop bc			;4d22
	djnz L_4D14		;4d23   ; todos
	jp vuelo_cede		;4d25   ; y el siguiente cuadro
vuela_uno:		; Un objeto: +0 tipo (0 = libre), +1 el contador de pasos, +2/+3 la ruta, +4 el estado (bit 7 = en espejo), +5 la direccion (0-31), +6 la velocidad, +9 la casilla, +10 repeticiones, +11 las balas, +13 la direccion pedida, +14/+15 la vuelta de 0x82
	push hl			;4d28   ; IY = el objeto
	pop iy		;4d29
	ld a,(hl)			;4d2b   ; el tipo
	and a			;4d2c
	ret z			;4d2d   ; libre: nada
	dec a			;4d2e   ; A' = (tipo - 1) x 32: el bloque de dibujos de su tipo
	add a,a			;4d2f
	add a,a			;4d30
	add a,a			;4d31
	add a,a			;4d32
	add a,a			;4d33
	ex af,af'			;4d34   ; en A'
	inc hl			;4d35   ; +1
	ld a,(iy+006h)		;4d36   ; la velocidad (+6) da cuanto se resta al contador cada cuadro: tabla 0x4D57
	ld de,04d57h		;4d39   ; la tabla
	add a,e			;4d3c   ; + la velocidad
	ld e,a			;4d3d
	jr nc,L_4D41		;4d3e
	inc d			;4d40
L_4D41:
	ld a,(de)			;4d41   ; lo que resta
	ld b,a			;4d42
	ld a,(hl)			;4d43   ; el contador...
	sub b			;4d44   ; ...menos eso
	ld (hl),a			;4d45
	call c,ruta_paso		;4d46   ; al pasar de 0, el siguiente paso de la ruta
	inc hl			;4d49   ; +4
	inc hl			;4d4a
	inc hl			;4d4b
	ld a,(hl)			;4d4c   ; el estado (+4 sin el espejo) elige que hacer con el objeto: tabla 0x4F12
	and 07fh		;4d4d   ; sin el espejo
	inc hl			;4d4f   ; +5
	ex de,hl			;4d50   ; DE = +5
	ld hl,04f12h		;4d51   ; los 17 estados
	jp despacha		;4d54   ; a su rutina

; ----------------------------------------------------------------------
; DATOS velocidades: Lo que resta cada cuadro al contador de pasos segun la
;   velocidad (+6): 4, 7, 10, 14
;   0x4d57..0x4d5b  (4 bytes)
DATA_velocidades:
	defb 004h,007h,00ah,00eh	; 4d57

; ======================================================================
; CODIGO 0x4d5b..0x4da8  (77 bytes)
; ======================================================================


ruta_paso:		; Lee el siguiente byte de la ruta: bit 7 = orden (0x4DC8); si no, bits 0-4 = cuantos pasos, bit 6 = recto, bit 5 = girar a un lado o al otro
	inc hl			;4d5b   ; +2
	ld e,(hl)			;4d5c   ; la ruta
	inc hl			;4d5d
	ld d,(hl)			;4d5e   ; (HL = +3)
	dec (iy+00ah)		;4d5f   ; +10: repetir el mismo byte mientras queden repeticiones
	jp m,L_4D66		;4d62   ; sin repetir: el siguiente
	dec de			;4d65   ; repitiendo: el mismo otra vez
L_4D66:
	ld a,(de)			;4d66   ; el byte
	inc de			;4d67   ; avanza
	ld b,a			;4d68   ; en B
	bit 7,a		;4d69   ; bit 7:...
	jr nz,$+93		;4d6b   ; ...una orden (0x4DC8)
	inc hl			;4d6d   ; +4 corrido dos bits: el espejo (bit 7) cae en el bit 5
	ld c,(hl)			;4d6e   ; el estado
	rrc c		;4d6f
	rrc c		;4d71
	inc hl			;4d73   ; +5
	bit 6,a		;4d74   ; bit 6: sin girar
	jr nz,L_4D93		;4d76   ; recto
	xor c			;4d78   ; bit 5, ya corregido por el espejo, gira a un lado...
	bit 5,a		;4d79   ; bit 5:...
	ld a,(hl)			;4d7b   ; la direccion
	jr nz,L_4D88		;4d7c   ; ...a 1, sumar
	dec a			;4d7e   ; ...restando uno a la direccion (de 4 en 4 pasos se salta uno)...
	ld c,a			;4d7f   ; la nueva
	cpl			;4d80   ; cae en multiplo de 4?
	and 003h		;4d81
	jr nz,L_4D8F		;4d83   ; no
	dec c			;4d85   ; si: una mas
	jr L_4D8F		;4d86   ; sigue
L_4D88:
	inc a			;4d88   ; ...o sumando
	ld c,a			;4d89   ; la nueva
	and 003h		;4d8a   ; cae en multiplo de 4?
	jr nz,L_4D8F		;4d8c   ; no
	inc c			;4d8e   ; si: una mas
L_4D8F:
	ld a,c			;4d8f   ; la direccion nueva, 0-31
	and 01fh		;4d90   ; 0-31
	ld (hl),a			;4d92   ; +5
L_4D93:
	dec hl			;4d93   ; se guarda la ruta
	ld a,(hl)			;4d94   ; +4...
	and 080h		;4d95   ; ...el estado a 0, el espejo se queda
	ld (hl),a			;4d97   ; +4
	dec hl			;4d98   ; +3
	ld (hl),d			;4d99   ; la ruta
	dec hl			;4d9a   ; +2
	ld (hl),e			;4d9b
	dec hl			;4d9c   ; +1
	ld a,b			;4d9d   ; los pasos x 4 al contador (+1)
	and 01fh		;4d9e   ; los pasos...
	add a,a			;4da0   ; ...x 4...
	add a,a			;4da1
	add a,(hl)			;4da2   ; ...+ lo que sobro
	ld (hl),a			;4da3   ; el contador
	ret p			;4da4   ; positivo: listo
	ld (hl),000h		;4da5   ; si no, 0
	ret			;4da7

; ----------------------------------------------------------------------
; DATOS ordenes_ruta: Las 16 ordenes de la ruta (0x80-0x8F): mas o menos
;   velocidad, saltar, volver, estado, direccion pedida, y, x, velocidad,
;   direccion de golpe, acelerar segun la fase, ir a su casilla, bajar, el
;   rayo, el disparo...
;   0x4da8..0x4dc8  (32 bytes)
DATA_ordenes_ruta:
	defb 0e5h,04dh,0eah,04dh,0efh,04dh,0feh,04dh,006h,04eh,014h,04eh,032h,04eh,02bh,04eh	; 4da8  .M.M.M.M.N.N2N+N
	defb 043h,04eh,04ah,04eh,063h,04eh,06dh,04eh,0adh,04eh,0c1h,04eh,0cfh,04eh,0fbh,04eh	; 4db8  CNJNcNmN.N.N.N.N

; ======================================================================
; CODIGO 0x4dc8..0x4f06  (318 bytes)
; ======================================================================


ruta_orden:		; Una orden de la ruta: bit 6 = repetir el siguiente byte N veces; si no, la orden de la tabla 0x4DA8
	bit 6,a		;4dc8   ; bit 6: repetir
	jr nz,L_4DD5		;4dca   ; si
	and 07fh		;4dcc   ; el numero de orden
	push hl			;4dce   ; HL = +3, guardado
	ld hl,04da8h		;4dcf   ; las 16 ordenes
	jp despacha		;4dd2   ; a la suya
L_4DD5:
	and 03fh		;4dd5   ; cuantas veces...
	ld (iy+00ah),a		;4dd7   ; ...en +10
	jr $-116		;4dda   ; y a por el siguiente byte
ruta_guarda:		; Guarda la ruta y vuelve
	pop hl			;4ddc   ; HL = +3
	ld (hl),d			;4ddd   ; la ruta...
	dec hl			;4dde
	ld (hl),e			;4ddf   ; ...en +2/+3
	dec hl			;4de0   ; HL = +1
	ret			;4de1
ruta_sigue:		; Sigue leyendo la ruta
	pop hl			;4de2   ; HL = +3
	jr $-125		;4de3   ; al siguiente byte (0x4D66)
orden_mas_deprisa:		; 0x80: velocidad + 1
	inc (iy+006h)		;4de5   ; +6 + 1
	jr ruta_sigue		;4de8   ; sigue
orden_mas_despacio:		; 0x81: velocidad - 1
	dec (iy+006h)		;4dea   ; +6 - 1
	jr ruta_sigue		;4ded   ; sigue
orden_salta:		; 0x82: salta a la direccion de los dos bytes siguientes, guardando la vuelta en +14/+15
	ld a,(de)			;4def   ; el destino...
	ld b,a			;4df0
	inc de			;4df1
	ld a,(de)			;4df2   ; ...en dos bytes
	inc de			;4df3   ; la vuelta...
	ld (iy+00fh),d		;4df4
	ld (iy+00eh),e		;4df7   ; ...en +14/+15
	ld d,a			;4dfa   ; DE = el destino
	ld e,b			;4dfb
	jr ruta_sigue		;4dfc   ; sigue alli
orden_vuelve:		; 0x83: vuelve a donde dejo 0x82
	ld d,(iy+00fh)		;4dfe   ; la vuelta de +14/+15
	ld e,(iy+00eh)		;4e01
	jr ruta_sigue		;4e04   ; sigue alli
orden_estado:		; 0x84: +4 = el estado del byte siguiente (sin tocar el espejo)
	ld a,(de)			;4e06   ; el estado
	inc de			;4e07
	ld b,a			;4e08
	ld a,(iy+004h)		;4e09   ; +4...
	and 080h		;4e0c   ; ...el espejo...
	or b			;4e0e   ; ...y el estado nuevo
	ld (iy+004h),a		;4e0f
	jr ruta_guarda		;4e12   ; y deja la ruta aqui
orden_direccion:		; 0x85: la direccion (+13) del byte siguiente, dada la vuelta si va en espejo
	ld a,(de)			;4e14   ; la direccion
	ld b,a			;4e15
	inc de			;4e16
	ld a,(iy+004h)		;4e17   ; en espejo?
	and 080h		;4e1a
	jr nz,L_4E23		;4e1c   ; si
	ld (iy+00dh),b		;4e1e   ; no: +13 tal cual
	jr ruta_sigue		;4e21   ; sigue
L_4E23:
	ld a,01fh		;4e23   ; 31 - la direccion...
	sub b			;4e25
	ld (iy+00dh),a		;4e26   ; ...en +13
	jr ruta_sigue		;4e29   ; sigue
orden_sprite_y:		; 0x87: la y del sprite
	ld a,(de)			;4e2b   ; la y...
	inc de			;4e2c
	ld (ix+000h),a		;4e2d   ; ...al sprite
	jr ruta_sigue		;4e30   ; sigue
orden_sprite_x:		; 0x86: la x del sprite (en espejo, 0xC0 - x)
	ld a,(de)			;4e32   ; la x
	inc de			;4e33
L_4E34:
	bit 7,(iy+004h)		;4e34   ; en espejo?
	jr z,L_4E3E		;4e38   ; no
	neg		;4e3a   ; si: 0xC0 - x
	add a,0c0h		;4e3c
L_4E3E:
	ld (ix+001h),a		;4e3e   ; al sprite
	jr ruta_sigue		;4e41   ; sigue
orden_velocidad:		; 0x88: velocidad = byte siguiente
	ld a,(de)			;4e43   ; la velocidad...
	inc de			;4e44
	ld (iy+006h),a		;4e45   ; ...en +6
	jr ruta_sigue		;4e48   ; sigue
orden_giro:		; 0x89: la direccion (+5) del byte siguiente, de golpe, dada la vuelta en espejo
	ld a,(de)			;4e4a   ; la direccion
	ld b,a			;4e4b
	inc de			;4e4c
	ld a,(iy+004h)		;4e4d   ; en espejo?
	and 080h		;4e50
	jr nz,L_4E5A		;4e52   ; si
	ld (iy+005h),b		;4e54   ; no: +5 tal cual
	jp ruta_sigue		;4e57   ; sigue
L_4E5A:
	ld a,01fh		;4e5a   ; 31 - la direccion...
	sub b			;4e5c
	ld (iy+005h),a		;4e5d   ; ...en +5
	jp ruta_sigue		;4e60   ; sigue
orden_si_acelera:		; 0x8A: en las fases con 0xE4DD puesto (bit 0 del byte 1 de la tabla de fases), velocidad + 1
	ld a,(0e4ddh)		;4e63
	and a			;4e66   ; 0xE4DD puesto:...
	jp nz,orden_mas_deprisa		;4e67   ; ...mas deprisa
	jp ruta_sigue		;4e6a   ; no: sigue
orden_a_casilla:		; 0x8B: vuelve arriba (+0x30 en y) y apunta a la x de su casilla de la formacion (0xE32D + casilla), o a la nave si esta bajando a por ella
	ld a,(0e093h)		;4e6d   ; las balas de vuelta...
	ld (iy+00bh),a		;4e70   ; ...en +11
	push ix		;4e73   ; HL = el sprite
	pop hl			;4e75
	ld a,(hl)			;4e76   ; la y...
	add a,030h		;4e77   ; ...+ 0x30: reaparece por arriba
	ld (hl),a			;4e79
	ld a,(0e00dh)		;4e7a   ; todos al ataque?
	cp 002h		;4e7d
	jr nz,L_4E9F		;4e7f   ; no: a la casilla
	ld a,(0e018h)		;4e81   ; la nave reapareciendo?
	and a			;4e84
	jr nz,L_4E9F		;4e85   ; si: a la casilla
	inc l			;4e87   ; la x del sprite
	ld a,(hl)			;4e88
	bit 7,(iy+004h)		;4e89   ; en espejo?
	jr z,L_4E93		;4e8d   ; no
	neg		;4e8f   ; si: 0xC0 - x
	add a,0c0h		;4e91
L_4E93:
	sub 070h		;4e93   ; - 0x70...
	jp p,L_4E9A		;4e95   ; ...positivo
	add a,050h		;4e98   ; si no, + 0x50
L_4E9A:
	add a,020h		;4e9a   ; + 0x20: la x de la vuelta
	jp L_4E34		;4e9c   ; al sprite (por 0x4E34)
L_4E9F:
	ld a,(iy+009h)		;4e9f   ; la casilla
	ld hl,0e32dh		;4ea2   ; las x de las casillas
	add a,l			;4ea5
	ld l,a			;4ea6
	jr nc,L_4EAA		;4ea7
	inc h			;4ea9
L_4EAA:
	ld a,(hl)			;4eaa   ; la x de su casilla
	jr L_4E3E		;4eab   ; al sprite
orden_baja:		; 0x8C: con la nave fuera o reapareciendo, la ruta de 0x5FEE (bajar de largo)
	ld a,(0e018h)		;4ead   ; reapareciendo?
	and a			;4eb0
	jr nz,L_4EBB		;4eb1   ; si: de largo
	ld a,(0e00dh)		;4eb3   ; todos al ataque?
	cp 002h		;4eb6
	jp z,ruta_sigue		;4eb8   ; si: sigue la ruta
L_4EBB:
	ld de,05feeh		;4ebb   ; la ruta de bajar de largo
	jp ruta_sigue		;4ebe   ; alli
orden_deprisa_fase:		; 0x8D: con 0xE085 puesto, velocidad 2
	ld a,(0e085h)		;4ec1   ; 0xE085
	and a			;4ec4
	jp z,ruta_sigue		;4ec5   ; a 0: sigue
	ld (iy+006h),002h		;4ec8   ; velocidad 2
	jp ruta_sigue		;4ecc   ; sigue
orden_rayo:		; 0x8E: si no hay otro rayo (0xE120), el jefe se para a echarlo: estado 9
	ld hl,0e120h		;4ecf   ; el rayo
	ld a,(hl)			;4ed2   ; ya hay uno?
	and a			;4ed3
	jp nz,ruta_sigue		;4ed4   ; si: sigue
	ld (hl),001h		;4ed7   ; abriendose
	inc hl			;4ed9   ; +1:...
	ld a,(ix+001h)		;4eda   ; ...la x del jefe
	ld (hl),a			;4edd
	inc hl			;4ede   ; +2:...
	ld (hl),000h		;4edf   ; ...la cuenta a 0
	pop hl			;4ee1   ; HL = +3
	push hl			;4ee2
	ld a,l			;4ee3   ; el objeto...
	and 0f0h		;4ee4
	ld (0e125h),a		;4ee6   ; ...en 0xE125: el jefe del rayo
	ld a,(iy+004h)		;4ee9   ; +4: el espejo...
	and 080h		;4eec
	or 009h		;4eee   ; ...y el estado 9
	ld (iy+004h),a		;4ef0
	ld a,001h		;4ef3   ; el sonido...
	ld (0e1b8h),a		;4ef5   ; ...de 0xE1B8
	jp ruta_guarda		;4ef8   ; y deja la ruta aqui
orden_si_jefe:		; 0x8F: los jefes (tipo 2) siguen; los demas vuelven a donde dejo 0x82
	ld a,(iy+000h)		;4efb   ; el tipo
	cp 002h		;4efe   ; 2 (jefe)?
	jp z,ruta_sigue		;4f00   ; si: sigue
	jp orden_vuelve		;4f03   ; los demas: vuelven

; ----------------------------------------------------------------------
; DATOS trozo_sin_salto: 12 bytes que son codigo (ld a,(0xE018) / and a / jp
;   nz,0x4DEF / inc de x2 / jp 0x4DE2: saltar la ruta si la nave reaparece)
;   pero ninguna tabla ni salto los nombra
;   0x4f06..0x4f12  (12 bytes)
DATA_trozo_sin_salto:
	defb 03ah,018h,0e0h,0a7h,0c2h,0efh,04dh,013h,013h,0c3h,0e2h,04dh	; 4f06  :.....M....M

; ----------------------------------------------------------------------
; DATOS estados_volador: Los 17 estados del objeto que vuela (+4 sin el bit
;   7): 0x4F34 volando, 0x4FD9, 0x503F...
;   0x4f12..0x4f34  (34 bytes)
DATA_estados_volador:
	defb 034h,04fh,0d9h,04fh,03fh,050h,0c1h,050h,049h,051h,076h,051h,0d5h,04fh,093h,051h	; 4f12  4O.O?P.PIQvQ.O.Q
	defb 0b6h,051h,094h,052h,083h,051h,0ach,052h,0ceh,051h,0fdh,051h,077h,052h,093h,052h	; 4f22  .Q.R.Q.R.Q.QwR.R
	defb 06eh,051h	; 4f32

; ======================================================================
; CODIGO 0x4f34..0x50b9  (389 bytes)
; ======================================================================


volando:		; Estado 0: avanza en su direccion: el paso de la tabla de 0x9FA0 (velocidad x 32 + direccion, con la velocidad 1-3) sumado a la fraccion, y el entero al sprite
	ex de,hl			;4f34   ; HL = +5
	ld a,(hl)			;4f35   ; la direccion
	ld b,a			;4f36   ; en B
	inc hl			;4f37   ; +6
	ld a,(hl)			;4f38   ; la velocidad
	inc hl			;4f39   ; +7: la fraccion de la y
	and 003h		;4f3a   ; sin pasos en esta direccion (bits 0-1), quieto
	jr z,L_4F9A		;4f3c   ; velocidad 0: quieto
	rrca			;4f3e   ; x 32...
	rrca			;4f3f
	rrca			;4f40
	add a,b			;4f41   ; ...+ la direccion
	ld de,09f80h		;4f42   ; la tabla de pasos
	add a,e			;4f45
	ld e,a			;4f46
	jr nc,L_4F4A		;4f47
	inc d			;4f49
L_4F4A:
	ld a,(de)			;4f4a   ; la y: el paso + la fraccion; lo que pasa de 16 va al sprite
	add a,(hl)			;4f4b   ; ...+ la fraccion...
	add a,008h		;4f4c   ; ...+ 8
	ld b,a			;4f4e
	jp m,L_4F5A		;4f4f   ; negativo: hacia arriba
	cp 010h		;4f52   ; 0-15: no llega a un pixel
	jr c,L_4F66		;4f54   ; los pixeles...
	and 0f0h		;4f56   ; ...a la derecha
	jr L_4F5C		;4f58
L_4F5A:
	or 00fh		;4f5a   ; negativo: el nibble alto con signo
L_4F5C:
	rrca			;4f5c   ; / 16
	rrca			;4f5d
	rrca			;4f5e
	rrca			;4f5f
	add a,(ix+000h)		;4f60   ; + la y...
	ld (ix+000h),a		;4f63   ; ...del sprite
L_4F66:
	ld a,b			;4f66   ; lo que sobra...
	and 00fh		;4f67   ; ...0-15...
	sub 008h		;4f69   ; ...- 8
	ld (hl),a			;4f6b   ; en +7
	inc hl			;4f6c   ; +8: la fraccion de la x
	ld a,e			;4f6d   ; la x: la misma tabla 8 direcciones despues (un cuarto de vuelta: el coseno)
	add a,008h		;4f6e   ; la direccion + 8:...
	and 01fh		;4f70   ; ...la x esta 8 direcciones mas alla...
	ld b,a			;4f72
	ld a,e			;4f73   ; ...en la misma fila
	and 0e0h		;4f74
	or b			;4f76
	ld e,a			;4f77
	ld a,(de)			;4f78   ; el paso en x...
	add a,(hl)			;4f79   ; ...+ la fraccion...
	add a,008h		;4f7a   ; ...+ 8
	ld b,a			;4f7c
	jp m,L_4F88		;4f7d   ; negativo: a la izquierda
	cp 010h		;4f80   ; 0-15: no llega a un pixel
	jr c,L_4F94		;4f82
	and 0f0h		;4f84   ; los pixeles
	jr L_4F8A		;4f86   ; sigue
L_4F88:
	or 00fh		;4f88   ; negativo: el nibble alto con signo
L_4F8A:
	rrca			;4f8a   ; / 16
	rrca			;4f8b
	rrca			;4f8c
	rrca			;4f8d
	add a,(ix+001h)		;4f8e   ; + la x...
	ld (ix+001h),a		;4f91   ; ...del sprite
L_4F94:
	ld a,b			;4f94   ; lo que sobra...
	and 00fh		;4f95   ; ...0-15...
	sub 008h		;4f97   ; ...- 8
	ld (hl),a			;4f99   ; en +8
L_4F9A:
	ld a,(iy+004h)		;4f9a   ; el dibujo del sprite: el tipo (A') + la direccion redondeada a 8 posturas (de 4 en 4)
	and 07fh		;4f9d   ; sin el espejo
	cp 002h		;4f9f   ; estado 2?
	jr z,dibujo_volviendo		;4fa1   ; si: el dibujo poco a poco
	ld a,(iy+005h)		;4fa3   ; en los demas estados el dibujo sigue la direccion de vuelo (+5) de golpe
	inc a			;4fa6   ; la direccion + 2...
	inc a			;4fa7
	and 01ch		;4fa8   ; ...redondeada a 8 posturas
	ld b,a			;4faa
	ex af,af'			;4fab   ; el primer dibujo del tipo...
	add a,b			;4fac   ; ...+ la postura...
	ld (ix+002h),a		;4fad   ; ...el patron del sprite
	ret			;4fb0   ; listo
dibujo_volviendo:		; En el estado 2 (volviendo a la casilla) el dibujo (+13) se acerca a la postura de vuelo de uno en uno, no de golpe
	ld a,(iy+005h)		;4fb1   ; la direccion de vuelo
	inc a			;4fb4   ; + 2...
	inc a			;4fb5
	and 01ch		;4fb6   ; ...la postura
	ld b,a			;4fb8
	cp (iy+00dh)		;4fb9   ; ya es la del dibujo?
	jr nz,L_4FC4		;4fbc   ; no
	ex af,af'			;4fbe   ; si: el primer dibujo del tipo...
	add a,b			;4fbf   ; ...+ la postura...
	ld (ix+002h),a		;4fc0   ; ...al sprite
	ret			;4fc3   ; listo
L_4FC4:
	ld a,(iy+00dh)		;4fc4   ; la del dibujo
	and 01ch		;4fc7   ; la postura del dibujo...
	cp b			;4fc9   ; ...ya es la de vuelo?
	jr z,L_4FD1		;4fca   ; si
	inc b			;4fcc   ; no: la postura + 1
	ld (iy+00dh),b		;4fcd   ; en +13
	ret			;4fd0   ; listo
L_4FD1:
	dec (iy+00dh)		;4fd1   ; +13 menos uno
	ret			;4fd4   ; listo
gira_y_avanza:		; Estado 6: gira hacia la direccion pedida (+13) y avanza
	ld h,0ffh		;4fd5   ; H = 0xFF: avanza
	jr L_4FDB		;4fd7   ; sigue
gira_hacia:		; Estado 1: cada paso acerca la direccion (+5) a la pedida (+13) por el lado mas corto, saltando las diagonales de 4 en 4, sin avanzar (H = 0)
	ld h,000h		;4fd9   ; H = 0: sin avanzar
L_4FDB:
	ld b,(iy+00dh)		;4fdb   ; la direccion pedida
	ld a,b			;4fde
	cpl			;4fdf   ; cae en la cuarta del grupo?
	and 003h		;4fe0
	jr nz,L_4FE9		;4fe2   ; no
	ld a,b			;4fe4   ; si:...
	inc a			;4fe5   ; ...la siguiente
	and 01fh		;4fe6   ; 0-31
	ld b,a			;4fe8
L_4FE9:
	ld a,(de)			;4fe9   ; la direccion actual, sin caer en la cuarta de cada grupo
	ld c,a			;4fea   ; C = la direccion actual
	cpl			;4feb   ; cae en la cuarta del grupo?
	and 003h		;4fec
	jr nz,L_4FF5		;4fee   ; no
	ld a,c			;4ff0   ; si:...
	inc a			;4ff1   ; ...la siguiente
	and 01fh		;4ff2   ; 0-31
	ld c,a			;4ff4
L_4FF5:
	ld a,c			;4ff5   ; la diferencia, 0-31: menos de 16 se gira a un lado, si no al otro
	sub b			;4ff6   ; la diferencia
	jr z,L_5020		;4ff7   ; ninguna: ya esta
	and 01fh		;4ff9   ; 0-31
	cp 010h		;4ffb   ; menos de 16?
	jr nc,L_5009		;4ffd   ; no: sumar
	dec c			;4fff   ; si: restar uno
	ld a,c			;5000
	cpl			;5001   ; cae en la cuarta?
	and 003h		;5002
	jr nz,L_5011		;5004   ; no
	dec c			;5006   ; si: otra mas
	jr L_5011		;5007   ; sigue
L_5009:
	inc c			;5009   ; sumar uno
	ld a,c			;500a
	cpl			;500b   ; cae en la cuarta?
	and 003h		;500c
	jr nz,L_5011		;500e   ; no
	inc c			;5010   ; si: otra mas
L_5011:
	ld a,c			;5011
	and 01fh		;5012   ; 0-31
	ld (de),a			;5014   ; la direccion nueva en +5
	ld (iy+001h),07fh		;5015   ; +1 = 0x7F: el siguiente paso en seguida
	inc h			;5019   ; H = 0xFF?...
	jp z,volando		;501a   ; ...si: avanza
	jp L_4F9A		;501d   ; no: solo el dibujo
L_5020:
	ld (iy+001h),000h		;5020   ; ya mira donde debe: sigue con la ruta
	ret			;5024   ; y la ruta sigue
jefe_de_la_nave:		; El primer jefe vivo de 0xE300: su casilla (0xE0A7) y la x de la nave capturada encima de el (0xE331)
	ld b,004h		;5025   ; 4 jefes
	ld de,0e2ffh		;5027   ; desde 0xE300
L_502A:
	inc de			;502a   ; el siguiente
	ld a,(de)			;502b   ; vivo?
	and a			;502c
	jr nz,L_5031		;502d   ; si
	djnz L_502A		;502f   ; los 4
L_5031:
	ld a,e			;5031   ; la casilla (0xE3xx)...
	ld (0e0a7h),a		;5032   ; ...en 0xE0A7
	add a,a			;5035   ; x 16...
	add a,a			;5036
	add a,a			;5037
	add a,a			;5038
	add a,048h		;5039   ; ...+ 0x48: su x
	ld (0e331h),a		;503b   ; en 0xE331
	ret			;503e   ; listo
a_su_casilla:		; Estado 2: vuelve a su casilla de la formacion: apunta a ella (0x52D4) y, a menos de 8 pixeles, se posa
	push de			;503f   ; DE = +5, guardado
	push iy		;5040   ; HL = el objeto
	pop hl			;5042
	ld a,(hl)			;5043   ; la nave capturada (tipo 1) busca al jefe que la lleva
	dec a			;5044   ; tipo 1?...
	call z,jefe_de_la_nave		;5045   ; ...la nave capturada: su jefe
	ld a,(iy+009h)		;5048   ; la casilla +9: 0-44 es la formacion; mas, sin casilla
	cp 02dh		;504b   ; 45 o mas?...
	jr nc,sin_casilla		;504d   ; ...sin casilla
	add a,02dh		;504f   ; la x (0xE32D + casilla) y la y (0xE35A + casilla) de su sitio, con el vaiven
	ld l,a			;5051   ; en 0xE3xx
	ld h,0e3h		;5052
	ld e,(hl)			;5054   ; E = la x
	add a,02dh		;5055   ; + 45 mas...
	ld l,a			;5057
	ld d,(hl)			;5058   ; D = la y
	ld h,(ix+000h)		;5059   ; desde la y...
	ld l,(ix+001h)		;505c   ; ...y la x del sprite
	call direccion_a		;505f   ; la direccion hacia alli (A) y lo lejos que esta (B, C)
	ld h,a			;5062   ; la direccion en H
	ld a,b			;5063   ; las distancias...
	add a,c			;5064   ; ...sumadas...
	jr c,L_506B		;5065   ; ...pasan de 255: lejos
	cp 008h		;5067   ; menos de 8...
	jr c,L_5095		;5069   ; ...ha llegado
L_506B:
	ld b,h			;506b   ; B = la direccion
	pop de			;506c   ; DE = +5
	ld a,(de)			;506d   ; gira hacia ella, de uno en uno
	ld c,a			;506e   ; C = la direccion actual
	sub b			;506f   ; la diferencia
	jr z,L_508A		;5070   ; ninguna
	and 01fh		;5072   ; 0-31
	cp 010h		;5074   ; menos de 16?
	jr nc,L_5082		;5076   ; no: sumar
	dec c			;5078   ; si: restar uno
	ld a,c			;5079
	cpl			;507a   ; cae en la cuarta?
	and 003h		;507b
	jr nz,L_508A		;507d   ; no
	dec c			;507f   ; si: otra mas
	jr L_508A		;5080   ; sigue
L_5082:
	inc c			;5082   ; sumar uno
	ld a,c			;5083
	cpl			;5084   ; cae en la cuarta?
	and 003h		;5085
	jr nz,L_508A		;5087   ; no
	inc c			;5089   ; si: otra mas
L_508A:
	ld a,c			;508a
	and 01fh		;508b   ; 0-31
	ld (de),a			;508d   ; en +5
	ld (iy+001h),07fh		;508e   ; el siguiente paso en seguida
	jp volando		;5092   ; y avanza
L_5095:
	ld (iy+001h),000h		;5095   ; ya esta: se posa encima
	ld (ix+000h),d		;5099   ; el sprite...
	ld (ix+001h),e		;509c   ; ...en su sitio
	pop de			;509f   ; DE = +5
	ret			;50a0   ; listo
sin_casilla:		; Sin casilla en la formacion: la ruta corta de 0x50B9 recta hacia arriba
	inc l			;50a1   ; +1...
	ld (hl),000h		;50a2   ; ...el contador a 0
	ld de,050b9h		;50a4   ; la ruta de subir
	inc l			;50a7   ; +2...
	ld (hl),e			;50a8
	inc l			;50a9   ; ...+3
	ld (hl),d			;50aa
	ld d,(ix+000h)		;50ab   ; desde el sprite...
	ld e,(ix+001h)		;50ae
	call direccion_a_la_nave		;50b1   ; ...la direccion a la nave
	ld (iy+00dh),a		;50b4   ; en +13
	pop de			;50b7   ; DE = +5
	ret			;50b8   ; listo

; ----------------------------------------------------------------------
; DATOS ruta_subir: Ruta: velocidad 2, estado 6, 15 veces 8 pasos recto,
;   estado 5
;   0x50b9..0x50c1  (8 bytes)
DATA_ruta_subir:
	defb 088h,002h,084h,006h,0cfh,048h,084h,005h	; 50b9  .....H..

; ======================================================================
; CODIGO 0x50c1..0x532b  (618 bytes)
; ======================================================================


se_posa:		; Estado 3: llega a la casilla y queda quieto en ella (+1 = 0x88): la casilla se marca ocupada (2 = jefe ya tocado)
	ld a,(iy+000h)		;50c1   ; el tipo
	dec a			;50c4   ; 1?...
	jr z,nave_capturada_baja		;50c5   ; ...la nave capturada
	ld (iy+001h),088h		;50c7   ; +1 = 0x88: quieto un rato
	inc (iy+004h)		;50cb   ; el estado siguiente (4)
	inc de			;50ce   ; +7
	inc de			;50cf
	xor a			;50d0   ; la fraccion...
	ld (de),a			;50d1   ; ...a 0
	ld h,0e3h		;50d2   ; la casilla 0-4 con el jefe tocado (color 4): 2; los demas, 1
	ld a,(iy+009h)		;50d4   ; la casilla
	ld l,a			;50d7
	cp 005h		;50d8   ; de las 5 de arriba?
	jr nc,L_50E7		;50da   ; no
	ld a,(ix+003h)		;50dc   ; el color...
	cp 004h		;50df   ; ...4: el jefe tocado?
	jr nz,L_50E7		;50e1   ; no
	ld (hl),002h		;50e3   ; si: 2
	jr L_50E9		;50e5   ; sigue
L_50E7:
	ld (hl),001h		;50e7   ; entera: 1
L_50E9:
	ld a,l			;50e9   ; el sprite justo encima del sitio
	add a,02dh		;50ea   ; + 45...
	ld l,a			;50ec
	ld a,(hl)			;50ed   ; la x...
	ld (ix+001h),a		;50ee   ; ...al sprite
	ld a,l			;50f1
	add a,02dh		;50f2   ; + 45 mas...
	ld l,a			;50f4
	ld a,(hl)			;50f5   ; la y...
	ld (ix+000h),a		;50f6   ; ...al sprite
	ld a,(iy+000h)		;50f9   ; el tipo cuenta en la formacion para que vuelvan a atacar (0xE014 + tipo - 2)
	dec a			;50fc   ; el tipo - 2
	dec a			;50fd
	cp 003h		;50fe   ; tipo 5?...
	jr z,cuenta_fila		;5100   ; ...cuenta por su casilla
	ret nc			;5102   ; mas: nada
	ld hl,0e014h		;5103   ; 0xE014...
	add a,l			;5106   ; ...+ tipo - 2
	ld l,a			;5107
	jr nc,L_510B		;5108
	inc h			;510a
L_510B:
	inc (hl)			;510b   ; uno mas que puede atacar
	ret			;510c   ; listo
nave_capturada_baja:		; La nave capturada se libera: fase 5, y el objeto 0xE4C0 baja con la ruta 0x8C55 a unirse a la nave del jugador
	ld (iy+000h),000h		;510d   ; este objeto, libre
	ld a,005h		;5111   ; la fase 5
	ld (0e028h),a		;5113
	ld hl,0e4d7h		;5116   ; uno menos volando
	dec (hl)			;5119
	ld hl,0e4c0h		;511a   ; el objeto 13
	ld (hl),001h		;511d   ; tipo 1
	inc l			;511f
	xor a			;5120   ; +1...
	ld (hl),a			;5121   ; ...= 0
	inc l			;5122
	ld bc,08c55h		;5123   ; la ruta de bajar a la nave
	ld (hl),c			;5126   ; +2
	inc l			;5127
	ld (hl),b			;5128   ; +3
	inc l			;5129
	call azar		;512a   ; el lado al azar...
	and 080h		;512d
	ld (hl),a			;512f   ; ...en +4
	ld a,l			;5130   ; +5 + 6...
	add a,006h		;5131
	ld l,a			;5133
	xor a			;5134
	ld (hl),a			;5135   ; ...+11 = 0
	inc l			;5136
	ld (hl),a			;5137   ; +12 = 0
	ld (0e0a5h),a		;5138   ; 0xE0A5 = 0
	ret			;513b   ; listo
cuenta_fila:		; Una mariposa (casilla < 25) o abeja de vuelta en la formacion: puede volver a bajar
	ld a,(iy+009h)		;513c   ; la casilla
	ld hl,0e015h		;513f   ; las mariposas
	cp 019h		;5142   ; menos de 25?
	jr c,L_5147		;5144   ; si
	inc hl			;5146   ; si no, las abejas
L_5147:
	inc (hl)			;5147   ; una mas que puede bajar
	ret			;5148   ; listo
quieto:		; Estado 4: posado en la casilla; cada dos trozos de la formacion se comprueba que sigue en su sitio (el vaiven la mueve)
	ld a,(0e051h)		;5149   ; el trozo de la formacion
	and 001h		;514c   ; impar:...
	ret nz			;514e   ; ...nada
	ld a,(iy+009h)		;514f   ; la casilla
	ld c,a			;5152
	ld h,0e3h		;5153   ; en 0xE3xx
	add a,02dh		;5155   ; + 45:...
	ld l,a			;5157
	ld a,(hl)			;5158   ; ...la x de su sitio
	cp (ix+001h)		;5159   ; la del sprite?
	jr nz,L_5169		;515c   ; no: a moverse
	ld a,l			;515e   ; + 45 mas:...
	add a,02dh		;515f
	ld l,a			;5161
	ld a,(hl)			;5162   ; ...la y
	cp (ix+000h)		;5163   ; la del sprite?
	jr nz,L_5169		;5166   ; no: a moverse
	ret			;5168   ; en su sitio
L_5169:
	ld (iy+001h),000h		;5169   ; el siguiente paso en seguida
	ret			;516d   ; listo
nave_capturada_fuera:		; Estado 16: la nave capturada desaparece; vuelve el jefe
	xor a			;516e   ; 0xE0A5 = 0: 12 objetos
	ld (0e0a5h),a		;516f
	inc a			;5172   ; 1...
	ld (0e0a8h),a		;5173   ; ...0xE0A8 = 1
se_va:		; Estado 5: el objeto se libera y su sprite sale de la pantalla (y = 0xE0)
	ld hl,0e4d7h		;5176   ; uno menos volando
	dec (hl)			;5179
	ld (iy+000h),000h		;517a   ; el objeto, libre
	ld (ix+000h),0e0h		;517e   ; el sprite fuera
	ret			;5182   ; listo
a_casilla_ya:		; Estado 10: se coloca en su casilla de golpe, estado 8
	ld (iy+001h),0c0h		;5183   ; +1 = 0xC0
	ld a,(iy+004h)		;5187   ; el espejo...
	and 080h		;518a
	or 008h		;518c   ; ...y el estado 8
	ld (iy+004h),a		;518e
	jr L_519A		;5191   ; sigue
a_casilla:		; Estado 7: se coloca en su casilla de golpe y pasa al estado siguiente
	ld (iy+001h),088h		;5193   ; +1 = 0x88
	inc (iy+004h)		;5197   ; el estado siguiente
L_519A:
	ld (iy+006h),000h		;519a   ; velocidad 0
	ld h,0e3h		;519e   ; en 0xE3xx
	ld l,(iy+009h)		;51a0   ; la casilla queda vacia mientras tanto
	ld (hl),000h		;51a3   ; la casilla vacia
	ld a,l			;51a5
	add a,02dh		;51a6   ; + 45:...
	ld l,a			;51a8
	ld a,(hl)			;51a9   ; ...la x...
	ld (ix+001h),a		;51aa   ; ...al sprite
	ld a,l			;51ad
	add a,02dh		;51ae   ; + 45 mas:...
	ld l,a			;51b0
	ld a,(hl)			;51b1   ; ...la y...
	ld (ix+000h),a		;51b2   ; ...al sprite
	ret			;51b5   ; listo
sale_disparando:		; Estado 8: al acabar la cuenta, el sonido de 0xE208 y vuelve a volar (estado 0)
	ld a,(iy+001h)		;51b6   ; la cuenta
	cp 009h		;51b9   ; menos de 9?
	ret nc			;51bb   ; no: esperar
	ld a,001h		;51bc   ; el sonido...
	ld (0e208h),a		;51be   ; ...de 0xE208
	ld (iy+001h),000h		;51c1   ; +1 = 0
	ld a,(iy+004h)		;51c5   ; el espejo...
	and 080h		;51c8   ; ...con el estado 0
	ld (iy+004h),a		;51ca
	ret			;51cd   ; listo
transforma_para:		; Estado 12: el enemigo que se transforma (tipo 5) se para en su casilla de la formacion: estado 13 y 60 cuadros (0xE097)
	ld (iy+001h),07fh		;51ce   ; +1 = 0x7F
	ld a,(iy+004h)		;51d2   ; el espejo...
	and 080h		;51d5
	or 00dh		;51d7   ; ...y el estado 13
	ld (iy+004h),a		;51d9
	ld (iy+006h),000h		;51dc   ; velocidad 0
	ld h,0e3h		;51e0   ; en 0xE3xx
	ld a,(iy+009h)		;51e2   ; su casilla
	add a,02dh		;51e5   ; + 45:...
	ld l,a			;51e7
	ld a,(hl)			;51e8   ; ...la x...
	ld (ix+001h),a		;51e9   ; ...al sprite
	ld a,l			;51ec
	add a,02dh		;51ed   ; + 45 mas:...
	ld l,a			;51ef
	ld a,(hl)			;51f0   ; ...la y...
	ld (ix+000h),a		;51f1   ; ...al sprite
	ld a,03ch		;51f4   ; 60 cuadros...
	ld (0e097h),a		;51f6   ; ...en 0xE097
	ld a,(iy+009h)		;51f9   ; A = la casilla
	ret			;51fc   ; listo
transforma_parpadea:		; Estado 13: 60 cuadros alternando su color con el del enemigo nuevo (0xE05C) cada 16; despues pasa a ser el nuevo (dibujo 0x80) y se desdobla en tres: dos objetos mas (0xE4A0 y 0xE4B0) con las rutas de 0xE09A y 0xE09C (medido jugando la fase 4)
	ld (iy+001h),07fh		;51fd   ; +1 = 0x7F
	ld hl,0e097h		;5201   ; la cuenta
	dec (hl)			;5204   ; menos uno
	jr z,L_5218		;5205   ; acabada
	ld a,(0e009h)		;5207   ; bit 4 del cuadro:...
	and 010h		;520a
	ld a,(iy+00ch)		;520c   ; ...el color propio (+12)...
	jr nz,L_5214		;520f   ; ...o...
	ld a,(0e05ch)		;5211   ; ...el de 0xE05C
L_5214:
	ld (ix+003h),a		;5214   ; al sprite
	ret			;5217   ; listo
L_5218:
	xor a			;5218   ; 0
	ld (iy+001h),a		;5219   ; +1 = 0
	ld a,(iy+004h)		;521c   ; el espejo...
	and 080h		;521f   ; ...con el estado 0
	ld (iy+004h),a		;5221
	ld a,(0e05ch)		;5224   ; el color de 0xE05C...
	ld (ix+003h),a		;5227   ; ...al sprite
	ld (ix+002h),080h		;522a   ; el patron 0x80
	ex de,hl			;522e   ; el objeto, copiado a 0xE4A0 y a 0xE4B0...
	ld a,l			;522f   ; el objeto...
	and 0f0h		;5230   ; ...desde +0
	ld l,a			;5232
	push hl			;5233   ; guardado
	ld de,0e4a0h		;5234   ; a 0xE4A0
	ld bc,00010h		;5237   ; 16 bytes
	ldir		;523a
	pop hl			;523c   ; otra vez el objeto
	ld a,l			;523d   ; ...y su sprite a 0xE7A8 y al siguiente
	ld c,010h		;523e   ; a 0xE4B0
	ldir		;5240
	srl a		;5242   ; el objeto / 4...
	srl a		;5244
	add a,080h		;5246   ; ...+ 0x80:...
	ld l,a			;5248
	ld h,0e7h		;5249   ; ...su sprite en 0xE7xx
	push hl			;524b   ; guardado
	ld de,0e7a8h		;524c   ; a 0xE7A8
	ld c,004h		;524f   ; 4 bytes
	ldir		;5251
	pop hl			;5253   ; otra vez el sprite
	ld c,004h		;5254   ; a 0xE7AC
	ldir		;5256
	ld a,0ffh		;5258   ; +9 = 0xFF: sin casilla en la formacion
	ld (0e4a9h),a		;525a   ; +9 del primero
	ld (0e4b9h),a		;525d   ; +9 del segundo
	ld hl,(0e09ah)		;5260   ; la ruta del primero...
	ld (0e4a2h),hl		;5263   ; ...en +2/+3
	ld hl,(0e09ch)		;5266   ; la del segundo...
	ld (0e4b2h),hl		;5269   ; ...en +2/+3
	ld hl,0e4d7h		;526c   ; dos mas volando
	inc (hl)			;526f
	inc (hl)			;5270
	ld a,001h		;5271   ; el sonido...
	ld (0e208h),a		;5273   ; ...de 0xE208
	ret			;5276   ; listo
espera_ruta:		; Estado 14: espera los cuadros del siguiente byte de la ruta (x 4) y pasa al estado siguiente
	ex de,hl			;5277   ; HL = +5
	dec l			;5278   ; +3
	dec l			;5279
	ld d,(hl)			;527a   ; la ruta
	dec l			;527b   ; +2
	ld e,(hl)			;527c
	dec l			;527d   ; +1
	ld a,(de)			;527e   ; el byte...
	add a,a			;527f   ; ...x 4...
	add a,a			;5280
	ld (hl),a			;5281   ; ...al contador
	inc l			;5282   ; +2
	ld a,(de)			;5283   ; (otra vez el byte)
	inc de			;5284   ; la ruta avanza...
	ld (hl),e			;5285   ; ...+2...
	inc l			;5286
	ld (hl),d			;5287   ; ...+3
	inc l			;5288   ; +4
	inc l			;5289   ; +5
	ex de,hl			;528a   ; DE = +5
	inc (iy+004h)		;528b   ; el estado siguiente
	ld (iy+006h),000h		;528e   ; velocidad 0
	ret			;5292   ; listo
nada:		; Estado 15: nada
	ret			;5293   ; nada
espera_rayo:		; Estado 9: quieto mientras dura el rayo (0xE120); despues vuelve a volar
	ld a,(0e120h)		;5294   ; el rayo
	and a			;5297
	jr z,L_529F		;5298   ; acabado
	ld (iy+001h),07fh		;529a   ; no: +1 = 0x7F, quieto
	ret			;529e   ; listo
L_529F:
	ld (iy+001h),000h		;529f   ; +1 = 0
	ld a,(iy+004h)		;52a3   ; el espejo...
	and 080h		;52a6   ; ...con el estado 0
	ld (iy+004h),a		;52a8
	ret			;52ab   ; listo
baja_hasta:		; Estado 11: avanza hasta que la y del sprite esta a menos de 4 de la del byte de la ruta, y entonces sigue la ruta
	push de			;52ac   ; DE = +5, guardado
	ex de,hl			;52ad   ; HL = +5
	dec l			;52ae   ; +3
	dec l			;52af
	ld d,(hl)			;52b0   ; la ruta
	dec l			;52b1   ; +2
	ld e,(hl)			;52b2
	dec l			;52b3   ; +1
	ld (hl),07fh		;52b4   ; = 0x7F
	ex de,hl			;52b6   ; HL = la ruta
	ld a,(ix+000h)		;52b7   ; la y del sprite...
	sub (hl)			;52ba   ; ...menos la del byte
	jp p,L_52C0		;52bb   ; positiva
	neg		;52be   ; el valor absoluto
L_52C0:
	cp 004h		;52c0   ; menos de 4?
	exx			;52c2   ; (BC, DE, HL a un lado)
	pop de			;52c3   ; DE = +5
	jp nc,volando		;52c4   ; no: avanza
	exx			;52c7
	ex de,hl			;52c8   ; HL = +1
	ld (hl),000h		;52c9   ; el contador a 0
	inc l			;52cb   ; +2
	inc de			;52cc   ; la ruta salta el byte...
	ld (hl),e			;52cd   ; ...+2...
	inc l			;52ce
	ld (hl),d			;52cf   ; ...+3
	exx			;52d0
	jp volando		;52d1   ; y avanza
direccion_a:		; La direccion (0-31) del punto HL (y, x) al DE, por octantes: B y C son las distancias; tabla 0x532B
	ld a,h			;52d4   ; las y desplazadas 0x20 para que no den la vuelta
	add a,020h		;52d5   ; + 0x20
	ld h,a			;52d7
	ld a,d			;52d8   ; la y de destino...
	add a,020h		;52d9   ; ...+ 0x20...
	sub h			;52db   ; ...menos la de origen
	jr nc,L_52F1		;52dc   ; hacia abajo
	neg		;52de   ; hacia arriba: H = 0x18 o 0 segun el lado
	ld c,a			;52e0   ; C = lo que sube
	ld a,e			;52e1   ; la x de destino...
	sub l			;52e2   ; ...menos la de origen
	jr nc,L_52EC		;52e3   ; a la derecha
	neg		;52e5   ; a la izquierda
	ld b,a			;52e7   ; B = lo que se mueve en x
	ld h,018h		;52e8   ; cuadrante 0x18
	jr L_5300		;52ea   ; sigue
L_52EC:
	ld b,a			;52ec   ; B = lo que se mueve en x
	ld h,000h		;52ed   ; cuadrante 0
	jr L_5300		;52ef   ; sigue
L_52F1:
	ld c,a			;52f1   ; hacia abajo: 0x10 u 8
	ld a,e			;52f2   ; la x de destino...
	sub l			;52f3   ; ...menos la de origen
	jr nc,L_52FD		;52f4   ; a la derecha
	neg		;52f6   ; a la izquierda
	ld b,a			;52f8   ; B = lo que se mueve en x
	ld h,010h		;52f9   ; cuadrante 0x10
	jr L_5300		;52fb   ; sigue
L_52FD:
	ld b,a			;52fd   ; B = lo que se mueve en x
	ld h,008h		;52fe
L_5300:
	ld a,b			;5300   ; B = la distancia corta, C = la larga; si se cambian, el otro medio octante (+4)
	cp c			;5301   ; la x mayor que la y?
	jr c,L_530A		;5302   ; no
	ld b,c			;5304   ; se cambian...
	ld c,a			;5305
	ld a,004h		;5306   ; ...+ 4
	add a,h			;5308
	ld h,a			;5309
L_530A:
	ld a,c			;530a   ; cuanto de la larga es la corta: menos de 1/8, 1/4, 1/2 o mas: 0-3 dentro del medio octante
	srl a		;530b   ; la larga / 4...
	srl a		;530d
	ld l,a			;530f   ; ...en L
	srl a		;5310   ; / 8
	cp b			;5312   ; la corta no llega a 1/8:...
	jr nc,L_5320		;5313   ; ...0
	inc h			;5315   ; 1
	add a,l			;5316   ; 3/8
	cp b			;5317   ; no llega
	jr nc,L_5320		;5318
	inc h			;531a   ; 2
	add a,a			;531b   ; 3/4
	cp b			;531c   ; no llega
	jr nc,L_5320		;531d
	inc h			;531f   ; 3
L_5320:
	ld a,h			;5320
	ld hl,0532bh		;5321   ; la tabla de direcciones
	add a,l			;5324
	ld l,a			;5325
	jr nc,L_5329		;5326
	inc h			;5328
L_5329:
	ld a,(hl)			;5329   ; la direccion 0-31
	ret			;532a   ; lista

; ----------------------------------------------------------------------
; DATOS direcciones: Las 32 direcciones por octante y cuanto de inclinadas (la
;   lee 0x5321)
;   0x532b..0x534b  (32 bytes)
DATA_direcciones:
	defb 000h,001h,002h,004h,008h,006h,005h,004h,010h,00eh,00dh,00ch,008h,009h,00ah,00ch	; 532b  ................
	defb 010h,011h,012h,014h,018h,016h,015h,014h,000h,01eh,01dh,01ch,018h,019h,01ah,01ch	; 533b  ................

; ======================================================================
; CODIGO 0x534b..0x5357  (12 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== TAREA 5: LA FASE DEL JUEGO (0xE028) =====
; ----------------------------------------------------------------------
fase_cede:		; Cede el cuadro y vuelve a empezar
	call cede		;534b   ; un cuadro
fase:		; Tarea 5: hace lo de la fase de juego de 0xE028 con la tabla de 0x5357
	ld hl,05357h		;534e   ; las 12 fases
	ld a,(0e028h)		;5351   ; la de ahora
	jp despacha		;5354   ; a la suya

; ----------------------------------------------------------------------
; DATOS fases: Las 12 fases: 0, 6 y 7 la normal (0x536F); 1 0x53AE; 2 0x5436;
;   3 0x558E; 4 0x5634; 5 0x5680; 8 0x5404; 9 0x5558; 10 0x5503; 11 0x55E4
;   0x5357..0x536f  (24 bytes)
DATA_fases:
	defb 06fh,053h,0aeh,053h,036h,054h,08eh,055h,034h,056h,080h,056h,06fh,053h,06fh,053h	; 5357  oS.S6T.U4V.VoSoS
	defb 004h,054h,058h,055h,003h,055h,0e4h,055h	; 5367  .TXU.U.U

; ======================================================================
; CODIGO 0x536f..0x54f0  (385 bytes)
; ======================================================================


nave_mueve:		; Fases 0, 6 y 7: la nave (sprite de 0xE7B4) va a izquierda o derecha a 1,5 pixeles por cuadro (1 y 2 alternos), entre x = 8 y 0xB7
	ld hl,0e7b4h		;536f   ; y = 0xE0: sin nave
	ld a,(hl)			;5372   ; la y de la nave
	cp 0e0h		;5373
	jr z,$-42		;5375   ; sin nave: nada
	inc hl			;5377   ; la x
	ld de,0e029h		;5378   ; la cuenta que alterna
	ld a,(0e020h)		;537b   ; 0xE020: bit 0 = izquierda (0x539C), bit 1 = derecha; las dos o ninguna, quieta
	and a			;537e   ; ninguna:...
	jp z,fase_cede		;537f   ; ...quieta
	cp 003h		;5382   ; las dos:...
	jp z,fase_cede		;5384   ; ...quieta
	rrca			;5387   ; bit 0:...
	jp c,L_539C		;5388   ; ...a la izquierda
	ld a,(hl)			;538b   ; la x...
	cp 0b8h		;538c   ; ...en el tope derecho?
	jp nc,fase_cede		;538e   ; si: quieta
	ld a,(de)			;5391   ; 0xE029 alterna 1 y 2: 1,5 de media
	inc a			;5392   ; la cuenta + 1
	ld (de),a			;5393
	and 001h		;5394   ; 1 o 2...
	inc a			;5396
	add a,(hl)			;5397   ; ...+ la x
	ld (hl),a			;5398   ; a la derecha
	jp fase_cede		;5399   ; y el siguiente cuadro
L_539C:
	ld a,(hl)			;539c   ; la x...
	cp 008h		;539d   ; ...en el tope izquierdo?
	jp c,fase_cede		;539f   ; si: quieta
	ld a,(de)			;53a2
	inc a			;53a3   ; la cuenta + 1
	ld (de),a			;53a4
	and 001h		;53a5   ; -1 o -2...
	dec a			;53a7
	dec a			;53a8
	add a,(hl)			;53a9   ; ...+ la x
	ld (hl),a			;53aa   ; a la izquierda
	jp fase_cede		;53ab   ; y el siguiente cuadro
nave_doble_mueve:		; Fase 1: la nave doble; la segunda (0xE7B0) va 13 pixeles a la derecha y el tope es 0xAA
	ld hl,0e7b5h		;53ae   ; la x de la nave
	ld de,0e029h		;53b1   ; la cuenta que alterna
	ld a,(0e020h)		;53b4   ; el mando
	and a			;53b7
	jp z,fase_cede		;53b8   ; nada: quieta
	cp 003h		;53bb   ; las dos:...
	jp z,fase_cede		;53bd   ; ...quieta
	rrca			;53c0   ; bit 0:...
	jp c,L_53DC		;53c1   ; ...a la izquierda
	ld a,(hl)			;53c4   ; la x...
	cp 0aah		;53c5   ; ...en el tope derecho de la doble?
	jp nc,fase_cede		;53c7   ; si: quieta
	ld a,(de)			;53ca
	inc a			;53cb   ; la cuenta + 1
	ld (de),a			;53cc
	and 001h		;53cd   ; 1 o 2...
	inc a			;53cf
	add a,(hl)			;53d0   ; ...+ la x
	ld (hl),a			;53d1   ; a la derecha
	dec l			;53d2   ; la x de la segunda (0xE7B1)...
	dec l			;53d3
	dec l			;53d4
	dec l			;53d5
	add a,00dh		;53d6   ; ...13 mas alla
	ld (hl),a			;53d8
	jp fase_cede		;53d9   ; y el siguiente cuadro
L_53DC:
	ld a,(hl)			;53dc   ; la x...
	cp 008h		;53dd   ; ...en el tope izquierdo?
	jp c,fase_cede		;53df   ; si: quieta
	ld a,(de)			;53e2
	inc a			;53e3   ; la cuenta + 1
	ld (de),a			;53e4
	and 001h		;53e5   ; -1 o -2...
	dec a			;53e7
	dec a			;53e8
	add a,(hl)			;53e9   ; ...+ la x
	ld (hl),a			;53ea   ; a la izquierda
	dec l			;53eb   ; la x de la segunda...
	dec l			;53ec
	dec l			;53ed
	dec l			;53ee
	add a,00dh		;53ef   ; ...13 mas alla
	ld (hl),a			;53f1
	jp fase_cede		;53f2   ; y el siguiente cuadro
rayo_fallido:		; El jefe que tiraba del rayo ha caido antes de atrapar la nave: fase 8, las estrellas otra vez a su velocidad
	ld a,008h		;53f5   ; la fase 8
	ld (0e028h),a		;53f7
	xor a			;53fa   ; 0xE1C0 = 0
	ld (0e1c0h),a		;53fb
	ld a,(0e063h)		;53fe   ; la velocidad de las estrellas...
	ld (0e060h),a		;5401   ; ...la de siempre
nave_vuelve_abajo:		; Fase 8: la nave liberada baja girando (cada 4 cuadros un cuarto de vuelta) hasta su sitio (y = 0xA3) y la partida sigue
	ld hl,0e7b4h		;5404   ; la y de la nave
	inc (hl)			;5407   ; baja uno
	ld a,(hl)			;5408
	inc l			;5409   ; (0xE7B6:...
	inc l			;540a   ; ...el dibujo)
	cp 0a3h		;540b   ; en su sitio?
	jr z,L_542A		;540d   ; si
	ld de,0e029h		;540f   ; la cuenta
	ld a,(de)			;5412
	inc a			;5413   ; + 1
	ld (de),a			;5414
	and 003h		;5415   ; cada 4 cuadros...
	jp nz,fase_cede		;5417   ; ...no: nada
	ld a,(hl)			;541a   ; el dibujo
	and a			;541b
	jp z,fase_cede		;541c   ; mirando arriba (0): nada
	add a,004h		;541f   ; un cuarto de vuelta mas
	and 01fh		;5421
	ld (hl),a			;5423   ; el dibujo
	inc l			;5424
	ld (hl),00fh		;5425   ; el color blanco
	jp fase_cede		;5427   ; y el siguiente cuadro
L_542A:
	ld (hl),000h		;542a   ; mirando arriba
	xor a			;542c   ; 0...
	ld (0e028h),a		;542d   ; ...la fase 0...
	ld (0e018h),a		;5430   ; ...y 0xE018 = 0
	jp fase_cede		;5433   ; y el siguiente cuadro
nave_atrapada_sube:		; Fase 2: el rayo atrapa la nave: las estrellas se paran y la nave sube girando hacia la x del rayo (0xE121) hasta y = 0x78
	ld hl,0e1c0h		;5436   ; 0xE1C0
	ld a,(hl)			;5439
	and a			;543a
	jr nz,L_543E		;543b   ; ya puesto
	inc (hl)			;543d   ; si no, 1
L_543E:
	xor a			;543e   ; 0xE060 = 0xF0: las estrellas hacia atras, despacio
	ld (0e1b8h),a		;543f   ; 0xE1B8 = 0
	ld a,0f0h		;5442
	ld (0e060h),a		;5444   ; las estrellas hacia atras
	ld hl,0e7b4h		;5447   ; la y de la nave
	ld a,(hl)			;544a
	cp 078h		;544b   ; arriba del todo (0x78)?
	jr z,nave_capturada		;544d   ; si: atrapada
	dec (hl)			;544f   ; sube uno
	inc hl			;5450   ; la x
	ld a,(0e121h)		;5451   ; la x del rayo
	cp (hl)			;5454   ; ya esta
	jr z,L_545D		;5455   ; si
	jr c,L_545C		;5457   ; a la izquierda
	inc (hl)			;5459   ; a la derecha
	jr L_545D		;545a   ; sigue
L_545C:
	dec (hl)			;545c   ; a la izquierda
L_545D:
	inc hl			;545d   ; el dibujo
L_545E:
	ld a,(0e125h)		;545e   ; si el jefe del rayo (0xE125) ha caido, la nave se suelta (0x53F5)
	ld e,a			;5461   ; el objeto del jefe
	ld d,0e4h		;5462
	ld a,(de)			;5464   ; el tipo
	and a			;5465
	jr z,rayo_fallido		;5466   ; libre: ha caido
	ld de,0e029h		;5468   ; la cuenta
	ld a,(de)			;546b
	inc a			;546c   ; + 1
	ld (de),a			;546d
	and 003h		;546e   ; cada 4 cuadros
	jr nz,L_5478		;5470   ; no
	ld a,(hl)			;5472   ; el dibujo...
	add a,004h		;5473   ; ...un cuarto de vuelta mas
	and 01fh		;5475
	ld (hl),a			;5477   ; el dibujo
L_5478:
	ld hl,0e122h		;5478   ; la cuenta del rayo...
	ld (hl),000h		;547b   ; ...a 0: sigue abierto
	jp fase_cede		;547d   ; y el siguiente cuadro
nave_capturada:		; La nave llega al jefe: pasa a ser un objeto (ruta 0x5FF8) pegado a el, el sprite del jugador se va, fase 10 y FIGHTER CAPTURED
	inc l			;5480   ; el dibujo...
	inc l			;5481
	ld a,(hl)			;5482   ; ...mirando arriba?
	and a			;5483
	jr nz,L_545E		;5484   ; no: sigue girando
	ld hl,0e120h		;5486   ; el rayo, al estado 3 (recogerse)
	ld (hl),003h		;5489   ; = 3
	ld a,l			;548b   ; 0xE125:...
	add a,005h		;548c   ; ...el jefe del rayo
	ld l,a			;548e
	ld a,(hl)			;548f   ; el jefe que la lleva (0xE0A6)
	ld de,0e0a6h		;5490   ; en 0xE0A6
	ld (de),a			;5493
	inc de			;5494   ; 0xE0A7
	ld h,0e4h		;5495   ; en 0xE4xx
	inc a			;5497   ; +1
	ld l,a			;5498
	ld (hl),000h		;5499   ; el contador a 0
	inc l			;549b   ; +2
	ld bc,05ff8h		;549c   ; la ruta de subir con la nave
	ld (hl),c			;549f   ; +2
	inc l			;54a0
	ld (hl),b			;54a1   ; +3
	inc l			;54a2   ; +4
	ld (hl),000h		;54a3   ; = 0: el estado 0, sin espejo
	ld a,l			;54a5   ; +4 + 5...
	add a,005h		;54a6
	ld l,a			;54a8
	ld a,(hl)			;54a9   ; ...+9: su casilla...
	ld (de),a			;54aa   ; ...en 0xE0A7
	ld hl,0e7b4h		;54ab   ; el dibujo de la nave al sprite de 0xE7B0 y fuera el del jugador
	ld de,0e7b0h		;54ae   ; a 0xE7B0
	ld bc,00003h		;54b1   ; y, x y dibujo
	ldir		;54b4
	ld a,008h		;54b6   ; el color rojo...
	ld (de),a			;54b8   ; ...en 0xE7B3
	inc de			;54b9
	ld a,0e0h		;54ba   ; la del jugador...
	ld (de),a			;54bc   ; ...fuera (y = 0xE0)
	ld hl,0e028h		;54bd   ; la fase...
	ld (hl),00ah		;54c0   ; ...10
	xor a			;54c2   ; 0
	ld (0e1c0h),a		;54c3   ; 0xE1C0 = 0
	ld (0e029h),a		;54c6   ; la cuenta a 0
	inc a			;54c9   ; 1
	ld hl,0e4c0h		;54ca   ; el objeto 0xE4C0 (tipo 1, la nave capturada) con la ruta 0x8C55 y lado al azar
	ld (hl),a			;54cd   ; +0 = 1: la nave capturada
	inc l			;54ce   ; +1...
	xor a			;54cf
	ld (hl),a			;54d0   ; ...= 0
	inc l			;54d1   ; +2
	ld bc,08c55h		;54d2   ; su ruta
	ld (hl),c			;54d5   ; +2
	inc l			;54d6
	ld (hl),b			;54d7   ; +3
	inc l			;54d8   ; +4
	call azar		;54d9   ; el lado al azar
	and 080h		;54dc
	ld (hl),a			;54de   ; +4
	ld a,l			;54df   ; +4 + 6...
	add a,006h		;54e0
	ld l,a			;54e2
	xor a			;54e3
	ld (hl),a			;54e4   ; ...+10 = 0
	inc l			;54e5
	ld (hl),a			;54e6   ; +11 = 0
	ld hl,054f0h		;54e7   ; FIGHTER CAPTURED
	call texto		;54ea   ; a la pantalla
	jp fase_cede		;54ed   ; y el siguiente cuadro

; ----------------------------------------------------------------------
; DATOS texto_capturada: FIGHTER CAPTURED en la fila 12 (VRAM 0x1985), segunda
;   fuente (A = 0x71)
;   0x54f0..0x5503  (19 bytes)
DATA_texto_capturada:
	defb 085h,019h,010h,076h,079h,077h,078h,084h,075h,082h,000h,073h,071h,080h,084h,085h	; 54f0  ...vywx.u..sq...
	defb 082h,075h,074h	; 5500

; ======================================================================
; CODIGO 0x5503..0x579a  (663 bytes)
; ======================================================================


capturada_espera:		; Fase 10: 120 cuadros con el jefe quieto; a los 30, la musica de la captura; despues se borra el letrero y fase 4
	ld hl,0e029h		;5503   ; la cuenta
	inc (hl)			;5506   ; + 1
	ld a,(hl)			;5507
	cp 078h		;5508   ; 120 cuadros?
	jr nc,L_5527		;550a   ; si: acabado
	cp 01eh		;550c   ; a los 30...
	jr nz,L_551B		;550e   ; ...no
	ld a,001h		;5510   ; la musica de la captura...
	ld (0e238h),a		;5512   ; ...por tres canales
	ld (0e240h),a		;5515
	ld (0e248h),a		;5518
L_551B:
	ld a,(0e0a6h)		;551b   ; el jefe
	ld l,a			;551e
	inc l			;551f   ; +1
	ld h,0e4h		;5520   ; en 0xE4xx
	ld (hl),07fh		;5522   ; = 0x7F: quieto
	jp fase_cede		;5524   ; y el siguiente cuadro
L_5527:
	ld a,(0e0a6h)		;5527   ; el jefe
	ld l,a			;552a
	inc l			;552b   ; +1
	ld h,0e4h		;552c   ; en 0xE4xx
	ld (hl),000h		;552e   ; = 0: sigue su ruta
	ld hl,054f0h		;5530   ; el letrero...
	call texto_borra		;5533   ; ...borrado
	ld a,004h		;5536   ; la fase 4
	ld (0e028h),a		;5538
	jp fase_cede		;553b   ; y el siguiente cuadro
nave_explota:		; La nave cae: fase 9, la explosion (0xE1D8, 0xE228, 0xE230) y 0xE018 = 1 mientras reaparece
	ld a,009h		;553e   ; la fase 9
	ld (0e028h),a		;5540
	ld a,001h		;5543   ; 1:...
	ld (0e018h),a		;5545   ; ...reapareciendo
	ld (0e1d8h),a		;5548   ; la explosion...
	ld (0e228h),a		;554b   ; ...y sus...
	ld (0e230h),a		;554e   ; ...sonidos
	ld hl,0e0a5h		;5551   ; 0xE0A5...
	xor a			;5554
	ld (hl),a			;5555   ; ...= 0
	inc l			;5556
	ld (hl),a			;5557   ; 0xE0A6 = 0: la cuenta
nave_explota_sigue:		; Fase 9: 60 cuadros de explosion girando; despues espera a que no vuele nadie y la nave vuelve (fase 3)
	ld hl,0e0a6h		;5558   ; la cuenta
	inc (hl)			;555b   ; + 1
	ld a,(hl)			;555c
	cp 03ch		;555d   ; 60 cuadros?
	jr c,L_556A		;555f   ; no: sigue la explosion
	ld a,(0e4d7h)		;5561   ; vuela alguien...
	ld hl,0e092h		;5564   ; ...o hay balas?
	or (hl)			;5567
	jr z,L_5581		;5568   ; no: la nave vuelve
L_556A:
	ld a,(0e009h)		;556a   ; cada 4 cuadros...
	and 003h		;556d
	jp nz,L_557B		;556f   ; ...no
	ld hl,0e7b2h		;5572   ; el dibujo de 0xE7B2...
	ld a,(hl)			;5575   ; ...un cuarto de vuelta mas
	add a,004h		;5576
	and 01fh		;5578
	ld (hl),a			;557a   ; el dibujo
L_557B:
	inc l			;557b   ; el color...
	ld (hl),00fh		;557c   ; ...blanco
	jp nave_mueve		;557e   ; y la nave se mueve
L_5581:
	ld a,(0e7b4h)		;5581   ; la y del jugador
	cp 0e0h		;5584   ; fuera?...
	jp z,solo_la_rescatada		;5586   ; ...la rescatada ocupa su sitio
	ld a,003h		;5589   ; la fase 3
	ld (0e028h),a		;558b
nave_reaparece:		; Fase 3: la nave nueva entra girando hasta mirar arriba
	ld hl,0e7b2h		;558e   ; el dibujo de la segunda
	ld a,(hl)			;5591   ; mirando arriba?
	and a			;5592
	jr z,L_55A4		;5593   ; si
	ld a,(0e009h)		;5595   ; cada 4 cuadros...
	and 003h		;5598
	jr nz,L_55C0		;559a   ; ...no
	ld a,(hl)			;559c   ; un cuarto de vuelta mas
	add a,004h		;559d
	and 01fh		;559f
	ld (hl),a			;55a1   ; el dibujo
	jr L_55C0		;55a2   ; sigue
L_55A4:
	dec l			;55a4   ; la nave rescatada (sprite 0xE7B0) va a x = 0x67...
	ld a,(hl)			;55a5   ; la x
	cp 067h		;55a6   ; en 0x67?
	jr z,L_55B2		;55a8   ; si
	jr c,L_55AF		;55aa   ; a la derecha de 0x67
	dec (hl)			;55ac   ; a la izquierda
	jr L_55C0		;55ad   ; sigue
L_55AF:
	inc (hl)			;55af   ; a la derecha
	jr L_55C0		;55b0   ; sigue
L_55B2:
	ld a,(0e7b5h)		;55b2   ; ...y, con la del jugador ya en x = 0x5A, baja hasta y = 0xA3
	cp 05ah		;55b5   ; ...en 0x5A?
	jr nz,L_55C0		;55b7   ; no
	dec l			;55b9   ; la y
	ld a,(hl)			;55ba
	cp 0a3h		;55bb   ; en su sitio?
	jr z,nave_doble_lista		;55bd   ; si: las dos juntas
	inc (hl)			;55bf   ; baja uno
L_55C0:
	ld hl,0e7b5h		;55c0   ; la del jugador va a x = 0x5A
	ld a,(hl)			;55c3
	cp 05ah		;55c4   ; en 0x5A?
	jp z,fase_cede		;55c6   ; si: nada
	jr c,L_55CF		;55c9   ; a la izquierda
	dec (hl)			;55cb   ; a la izquierda
	jp fase_cede		;55cc   ; y el siguiente cuadro
L_55CF:
	inc (hl)			;55cf   ; a la derecha
	jp fase_cede		;55d0   ; y el siguiente cuadro
nave_doble_lista:		; Las dos naves juntas: fase 1 (la doble) y la partida sigue
	ld a,001h		;55d3   ; la fase 1
	ld (0e028h),a		;55d5
	xor a			;55d8   ; 0...
	ld (0e018h),a		;55d9   ; ...0xE018 = 0
	jp fase_cede		;55dc   ; y el siguiente cuadro
solo_la_rescatada:		; Sin nave propia en pantalla: fase 11, la rescatada ocupa su sitio
	ld a,00bh		;55df   ; la fase 11
	ld (0e028h),a		;55e1
rescatada_baja:		; Fase 11: la nave rescatada gira hasta mirar arriba, va a x = 0x60 y baja a y = 0xA3; alli pasa a ser la del jugador (0xE7B0 -> 0xE7B4) y fase 0
	ld hl,0e7b2h		;55e4   ; el dibujo de la rescatada
	ld a,(hl)			;55e7
	and a			;55e8   ; mirando arriba?
	jr z,L_55FC		;55e9   ; si
	ld a,(0e009h)		;55eb   ; cada 4 cuadros...
	and 003h		;55ee
	jp nz,fase_cede		;55f0   ; ...no
	ld a,(hl)			;55f3   ; un cuarto de vuelta mas
	add a,004h		;55f4
	and 01fh		;55f6
	ld (hl),a			;55f8   ; el dibujo
	jp fase_cede		;55f9   ; y el siguiente cuadro
L_55FC:
	dec l			;55fc   ; la x
	ld a,(hl)			;55fd
	cp 060h		;55fe   ; en 0x60?
	jr z,L_560C		;5600   ; si
	jr c,L_5608		;5602   ; a la derecha de 0x60
	dec (hl)			;5604   ; a la izquierda
	jp fase_cede		;5605   ; y el siguiente cuadro
L_5608:
	inc (hl)			;5608   ; a la derecha
	jp fase_cede		;5609   ; y el siguiente cuadro
L_560C:
	dec l			;560c   ; la y
	ld a,(hl)			;560d
	cp 0a3h		;560e   ; en su sitio?
	jr z,L_5616		;5610   ; si
	inc (hl)			;5612   ; baja uno
	jp fase_cede		;5613   ; y el siguiente cuadro
L_5616:
	ld hl,0e7b0h		;5616   ; la rescatada...
	ld de,0e7b4h		;5619   ; ...pasa a ser...
	ld bc,00004h		;561c   ; ...la del jugador
	ldir		;561f
	ld a,0e0h		;5621   ; y su sprite...
	ld (0e7b0h),a		;5623   ; ...fuera
	xor a			;5626   ; 0:...
	ld (0e028h),a		;5627   ; ...la fase 0...
	ld (0e017h),a		;562a   ; ...0xE017 = 0...
	xor a			;562d
	ld (0e018h),a		;562e   ; ...y 0xE018 = 0
	jp fase_cede		;5631   ; y el siguiente cuadro
capturada_sube:		; Fase 4: la nave capturada va pegada 16 pixeles encima del jefe (con su dibujo solo por debajo de y = 0x68) hasta que el jefe llega a la formacion
	ld de,0e0a7h		;5634   ; la casilla del jefe
	ld a,(de)			;5637
	ld l,a			;5638
	ld h,0e3h		;5639   ; en 0xE3xx
	ld a,(hl)			;563b   ; posado?
	and a			;563c
	jp nz,capturada_arriba		;563d   ; si: la nave sube
	dec de			;5640   ; 0xE0A6:...
	ld a,(de)			;5641   ; ...el objeto del jefe
	srl a		;5642   ; / 4...
	srl a		;5644
	add a,080h		;5646   ; ...+ 0x80:...
	ld l,a			;5648
	ld h,0e7h		;5649   ; ...su sprite
	ld de,0e7b0h		;564b   ; el de la capturada
	ld a,(hl)			;564e   ; la y del jefe
	cp 068h		;564f   ; por encima de 0x68?
	push af			;5651   ; (guardado)
	inc l			;5652
	add a,010h		;5653   ; + 16
	ld (de),a			;5655   ; la y
	inc e			;5656
	ld a,(hl)			;5657   ; la x del jefe...
	inc l			;5658
	ld (de),a			;5659   ; ...la x
	pop af			;565a
	jp nc,fase_cede		;565b   ; no: sin dibujo
	inc e			;565e
	ld a,(hl)			;565f   ; el dibujo del jefe...
	and 01fh		;5660   ; ...sin los bits de arriba
	ld (de),a			;5662   ; el dibujo
	jp fase_cede		;5663   ; y el siguiente cuadro
capturada_arriba:		; El jefe ya esta en su casilla: la nave capturada sube hasta salir por arriba; despues fase 5 y las estrellas a su velocidad
	ld hl,0e7b0h		;5666   ; la y de la capturada
	dec (hl)			;5669   ; sube uno
	jp p,fase_cede		;566a   ; aun dentro
	ld a,001h		;566d   ; 1...
	ld (0e017h),a		;566f   ; ...en 0xE017
	ld a,005h		;5672   ; la fase 5
	ld (0e028h),a		;5674
	ld a,(0e063h)		;5677   ; las estrellas...
	ld (0e060h),a		;567a   ; ...a su velocidad
	jp fase_cede		;567d   ; y el siguiente cuadro
con_capturada:		; Fase 5: la nave se mueve; mientras el jefe de la nave capturada siga en la formacion no pasa nada; si baja (tipo 2, con su casilla), la capturada va 16 pixeles detras
	ld hl,0e0a7h		;5680   ; la casilla del jefe
	ld e,(hl)			;5683
	ld c,e			;5684   ; C = la casilla
	ld d,0e3h		;5685   ; en 0xE3xx
	ex de,hl			;5687
	ld a,(hl)			;5688   ; posado?
	and a			;5689
	jp nz,nave_mueve		;568a   ; si: solo mover la nave
	dec de			;568d   ; el objeto del jefe (0xE0A6)
	ld a,(de)			;568e   ; el objeto del jefe
	ld l,a			;568f
	ld h,0e4h		;5690   ; en 0xE4xx
	ld a,(hl)			;5692   ; el tipo
	cp 002h		;5693   ; jefe?
	jr nz,busca_jefe		;5695   ; no: a buscarlo
	ld a,l			;5697
	add a,009h		;5698   ; +9
	ld l,a			;569a
	ld a,(hl)			;569b   ; su casilla
	cp c			;569c   ; la suya?
	jr nz,busca_jefe		;569d   ; no: a buscarlo
L_569F:
	xor a			;569f   ; 0...
	ld (0e0a5h),a		;56a0   ; ...0xE0A5 = 0
	ld a,(de)			;56a3   ; el objeto del jefe
	srl a		;56a4   ; / 4...
	srl a		;56a6
	add a,080h		;56a8   ; ...+ 0x80:...
	ld l,a			;56aa
	ld h,0e7h		;56ab   ; ...su sprite
	ld de,0e7b0h		;56ad   ; el de la capturada
	ld a,(hl)			;56b0   ; la y del jefe
	inc l			;56b1
	sub 010h		;56b2   ; - 16
	ld (de),a			;56b4   ; la y
	inc e			;56b5
	ld a,(hl)			;56b6   ; la x del jefe...
	inc l			;56b7
	ld (de),a			;56b8   ; ...la x
	inc e			;56b9
	ld a,(hl)			;56ba   ; el dibujo del jefe...
	and 01fh		;56bb   ; ...sin los bits de arriba
	ld (de),a			;56bd   ; el dibujo
	jp nave_mueve		;56be   ; y la nave se mueve
jefe_otro_objeto:		; El jefe esta en otro objeto: se apunta y sigue
	ld a,l			;56c1   ; el objeto...
	and 0f0h		;56c2   ; ...desde +0...
	ld (de),a			;56c4   ; ...en 0xE0A6
	jr L_569F		;56c5   ; sigue
busca_jefe:		; Busca entre los 12 objetos el jefe (tipo 2) de la casilla 0xE0A7
	ld hl,0e400h		;56c7   ; los objetos
	ld b,00ch		;56ca   ; 12
L_56CC:
	ld a,(hl)			;56cc   ; el tipo
	cp 002h		;56cd   ; jefe?
	jr z,L_56D9		;56cf   ; si
	ld a,l			;56d1   ; el siguiente...
	add a,010h		;56d2   ; ...16 mas alla
	ld l,a			;56d4
	djnz L_56CC		;56d5   ; los 12
	jr jefe_caido		;56d7   ; ninguno
L_56D9:
	ld a,l			;56d9   ; +9
	add a,009h		;56da
	ld l,a			;56dc   ; su casilla
	ld a,(hl)			;56dd
	cp c			;56de   ; la que buscamos?
	jp z,jefe_otro_objeto		;56df   ; si
	ld a,l			;56e2   ; +9 + 7:...
	add a,007h		;56e3   ; ...el siguiente
	ld l,a			;56e5
	djnz L_56CC		;56e6   ; los 12
jefe_caido:		; Ya no vuela: si la nave capturada sigue en pantalla, cae (0x553E); si no, fase 6 y un volador mas (la capturada baja a unirse)
	ld hl,0e7b0h		;56e8   ; la y de la capturada
	ld a,(hl)			;56eb
	inc a			;56ec   ; distinta de 0xFF...
	jp nz,nave_explota		;56ed   ; ...sigue en pantalla: la nave cae
	inc l			;56f0   ; el dibujo
	inc l			;56f1
	ld a,(hl)			;56f2
	and a			;56f3   ; distinto de 0...
	jp nz,nave_explota		;56f4   ; ...la nave cae
	ld a,006h		;56f7   ; la fase 6
	ld (0e028h),a		;56f9
	ld a,001h		;56fc   ; 1...
	ld (0e0a5h),a		;56fe   ; ...0xE0A5 = 1: 13 objetos
	ld hl,0e4d7h		;5701   ; uno mas volando
	inc (hl)			;5704
	jp nave_mueve		;5705   ; y la nave se mueve

; ----------------------------------------------------------------------
; ===== TAREA 6: LOS DISPAROS DE LA NAVE =====
; ----------------------------------------------------------------------
disparos_cede:		; Cede el cuadro y vuelve a empezar
	call cede		;5708   ; un cuadro
disparos:		; Tarea 6: dispara con el boton recien pulsado o, manteniendolo, cada 20 cuadros; dos disparos a la vez como mucho (0xE130, 6 bytes cada uno)
	ld a,(0e7b4h)		;570b   ; sin nave abajo (y - 0x80 >= 0x28) o en la fase 3, no se dispara
	sub 080h		;570e   ; la y - 0x80...
	cp 028h		;5710   ; ...entre 0x80 y 0xA7?
	jp nc,disparos_mueve		;5712   ; no: sin nave, solo mover
	ld a,(0e028h)		;5715   ; la fase
	cp 003h		;5718   ; 3: entrando
	jp z,disparos_mueve		;571a   ; sin disparar
	ld hl,0e021h		;571d   ; el boton recien pulsado
	ld a,(hl)			;5720
	and a			;5721   ; pulsado?
	jr nz,L_5734		;5722   ; si: dispara
	inc hl			;5724   ; mantenido: 0xE025 cuenta hasta 20
	ld a,(hl)			;5725
	and a			;5726   ; suelto?
	jp z,disparos_mueve		;5727   ; si: nada
	ld hl,0e025h		;572a   ; la cuenta
	inc (hl)			;572d   ; + 1
	ld a,(hl)			;572e
	cp 014h		;572f   ; 20?
	jp c,disparos_mueve		;5731   ; aun no
L_5734:
	xor a			;5734   ; la cuenta...
	ld (0e025h),a		;5735   ; ...a 0
	ld hl,0e130h		;5738   ; un hueco libre (bit 7 de +0)
	ld de,00006h		;573b   ; 6 bytes cada uno
	ld b,002h		;573e   ; 2
L_5740:
	bit 7,(hl)		;5740   ; libre?
	jr z,L_574A		;5742   ; si
	add hl,de			;5744   ; el siguiente
	djnz L_5740		;5745   ; los 2
	jp disparos_mueve		;5747   ; los dos en vuelo: nada
L_574A:
	ld a,001h		;574a   ; el sonido del disparo y uno mas en 0xE0F0 (disparos hechos)
	ld (0e190h),a		;574c   ; ...del disparo
	ld de,(0e0f0h)		;574f   ; los disparos hechos...
	inc de			;5753   ; ...+ 1
	ld (0e0f0h),de		;5754
	ld a,(0e028h)		;5758   ; fase 1 (la nave doble): 0x57AA
	dec a			;575b   ; 1:...
	jp z,disparo_doble		;575c   ; ...la nave doble
	ld (hl),080h		;575f   ; +0 = 0x80: en vuelo; +1/+3 el paso en y y en x segun el dibujo de la nave (0x579A): mientras gira, el disparo sale torcido
	inc hl			;5761   ; +1
	ld a,(0e7b6h)		;5762   ; el dibujo de la nave
	ld c,a			;5765
	rrca			;5766   ; / 2:...
	ld de,0579ah		;5767   ; ...en la tabla de 0x579A
	add a,e			;576a
	ld e,a			;576b
	jr nc,L_576F		;576c
	inc d			;576e
L_576F:
	ld a,(de)			;576f   ; el paso en y...
	inc de			;5770
	ld (hl),a			;5771   ; ...+1
	inc hl			;5772   ; +2...
	ld (hl),000h		;5773   ; ...= 0
	inc hl			;5775   ; +3
	ld a,(de)			;5776   ; el paso en x...
	ld (hl),a			;5777   ; ...+3
	inc hl			;5778   ; +4...
	ld (hl),000h		;5779   ; ...= 0
	ld hl,0e7b8h		;577b   ; el sprite del disparo: el siguiente de 0xE7B8 o 0xE7BC
	dec b			;577e   ; el segundo hueco...
	jr nz,L_5785		;577f   ; ...0xE7B8; el primero...
	ld a,l			;5781   ; ...0xE7BC
	add a,004h		;5782
	ld l,a			;5784
L_5785:
	ld de,0e7b4h		;5785   ; donde la nave, con el dibujo de la nave + 0xB0, blanco
	ld a,(de)			;5788   ; su y...
	inc e			;5789
	ld (hl),a			;578a   ; ...la del disparo
	inc l			;578b
	ld a,(de)			;578c   ; su x...
	inc e			;578d
	ld (hl),a			;578e   ; ...la del disparo
	inc l			;578f
	ld a,(de)			;5790   ; su dibujo...
	add a,0b0h		;5791   ; ...+ 0xB0:...
	ld (hl),a			;5793   ; ...el del disparo
	inc l			;5794
	ld (hl),00fh		;5795   ; blanco
	jp disparos_mueve		;5797   ; y a moverlos

; ----------------------------------------------------------------------
; DATOS paso_disparo: Por cada dibujo de la nave (8 giros): el paso en y y en
;   x del disparo, en 1/16 de pixel con signo
;   0x579a..0x57aa  (16 bytes)
DATA_paso_disparo:
	defb 0b3h,000h,0bfh,041h,000h,04dh,041h,041h,04dh,000h,041h,0bfh,000h,0b3h,0bfh,0bfh	; 579a  ...A.MAAM.A.....

; ======================================================================
; CODIGO 0x57aa..0x5a75  (715 bytes)
; ======================================================================


disparo_doble:		; La nave doble: el disparo va recto (0x81, paso 0xB3), 6 pixeles a la derecha, con el dibujo 0xD0
	ld (hl),081h		;57aa
	inc hl			;57ac   ; +1
	ld (hl),0b3h		;57ad   ; el paso en y
	inc hl			;57af   ; +2
	xor a			;57b0   ; 0
	ld (hl),a			;57b1   ; +2 = 0
	inc hl			;57b2
	ld (hl),a			;57b3   ; +3 = 0: recto
	inc hl			;57b4
	ld (hl),a			;57b5   ; +4 = 0
	ld hl,0e7b8h		;57b6   ; el segundo hueco...
	dec b			;57b9   ; ...0xE7B8; el primero...
	jr nz,L_57C0		;57ba
	ld a,l			;57bc   ; ...0xE7BC
	add a,004h		;57bd
	ld l,a			;57bf
L_57C0:
	ld de,0e7b4h		;57c0   ; la nave
	ld a,(de)			;57c3   ; su y...
	inc e			;57c4
	ld (hl),a			;57c5   ; ...la del disparo
	inc l			;57c6
	ld a,(de)			;57c7   ; su x...
	inc e			;57c8
	add a,006h		;57c9   ; ...+ 6...
	ld (hl),a			;57cb   ; ...la del disparo
	inc l			;57cc
	ld a,0d0h		;57cd   ; el dibujo 0xD0
	ld (hl),a			;57cf
	inc l			;57d0
	ld (hl),00fh		;57d1   ; blanco
disparos_mueve:		; Mueve los dos disparos; el que sale de la pantalla se pierde: 0xE0F2 + 1 (disparos perdidos) y fuera
	ld hl,0e130h		;57d3   ; los disparos
	ld de,0e7b8h		;57d6   ; sus sprites
	ld b,002h		;57d9   ; 2
L_57DB:
	push hl			;57db
	push de			;57dc
	bit 7,(hl)		;57dd   ; en vuelo?
	jp z,L_5814		;57df   ; no
	inc hl			;57e2   ; +1
	ld a,(hl)			;57e3   ; el paso en y
	inc hl			;57e4   ; +2: la fraccion
	call suma_paso		;57e5   ; los pixeles
	ld c,a			;57e8
	ld a,(de)			;57e9   ; la y...
	add a,c			;57ea   ; ...+ los pixeles
	ld (de),a			;57eb   ; la y
	cp 0f8h		;57ec   ; 0xF8 o mas: aun dentro
	jr nc,L_57F4		;57ee
	cp 0b8h		;57f0   ; 0xB8-0xF7:...
	jr nc,L_5804		;57f2   ; ...fuera
L_57F4:
	inc de			;57f4   ; la x
	inc hl			;57f5   ; +3
	ld a,(hl)			;57f6   ; el paso en x
	inc hl			;57f7   ; +4: la fraccion
	call suma_paso		;57f8   ; los pixeles
	ld c,a			;57fb
	ld a,(de)			;57fc   ; la x...
	add a,c			;57fd   ; ...+ los pixeles
	ld (de),a			;57fe   ; la x
	cp 0bah		;57ff   ; menos de 0xBA:...
	jp c,L_5814		;5801   ; ...dentro
L_5804:
	ld hl,(0e0f2h)		;5804   ; los disparos perdidos...
	inc hl			;5807   ; ...+ 1
	ld (0e0f2h),hl		;5808
	ld a,0e0h		;580b   ; y = 0xE0:...
	pop de			;580d   ; ...el sprite...
	ld (de),a			;580e   ; ...fuera
	pop hl			;580f
	ld (hl),000h		;5810   ; y el disparo, libre
	jr L_5816		;5812   ; sigue
L_5814:
	pop de			;5814
	pop hl			;5815
L_5816:
	ld a,e			;5816   ; el sprite siguiente
	add a,004h		;5817
	ld e,a			;5819
	ld a,006h		;581a   ; el disparo siguiente
	add a,l			;581c
	ld l,a			;581d
	jr nc,L_5821		;581e
	inc h			;5820
L_5821:
	djnz L_57DB		;5821   ; los 2
	jp disparos_cede		;5823   ; y el siguiente cuadro
suma_paso:		; Suma el paso A a la fraccion (HL) y da en A el entero que toca mover (con signo)
	add a,(hl)			;5826   ; el paso + la fraccion
	jp m,L_5836		;5827   ; negativo
	ld c,a			;582a   ; guardado
	and 00fh		;582b   ; la fraccion nueva...
	ld (hl),a			;582d   ; ...0-15
	ld a,c			;582e
	and 0f0h		;582f   ; los pixeles...
	rra			;5831   ; .../ 16
	rra			;5832
	rra			;5833
	rra			;5834
	ret			;5835   ; listo
L_5836:
	ld c,a			;5836   ; guardado
	or 0f0h		;5837   ; la fraccion nueva, negativa
	ld (hl),a			;5839
	ld a,c			;583a   ; los pixeles:...
	cpl			;583b   ; ...al reves...
	and 0f0h		;583c
	rra			;583e   ; .../ 16...
	rra			;583f
	rra			;5840
	rra			;5841
	neg		;5842   ; ...en negativo
	ret			;5844   ; listo

; ----------------------------------------------------------------------
; ===== TAREA 10: LAS BALAS DE LOS ENEMIGOS =====
; ----------------------------------------------------------------------
balas_cede:		; Cede el cuadro y vuelve a empezar
	call cede		;5845   ; un cuadro
balas:		; Tarea 10: cada dos cuadros (cada cuadro mientras entra la formacion) uno de los que vuelan, por turno, puede disparar a la nave; despues mueve las 8 balas
	ld a,(0e00dh)		;5848   ; 0xE00D
	dec a			;584b   ; 1: entrando...
	jr z,L_5856		;584c   ; ...todos los cuadros
	ld a,(0e009h)		;584e   ; si no, el cuadro...
	and 001h		;5851   ; ...par:...
	jp z,balas_mueve		;5853   ; ...solo mover
L_5856:
	ld hl,0e01ah		;5856   ; 0xE01A: espera antes de que nadie dispare
	ld a,(hl)			;5859   ; la espera
	and a			;585a
	jr z,L_5861		;585b   ; acabada
	dec (hl)			;585d   ; menos uno
	jp balas_mueve		;585e   ; y solo mover
L_5861:
	ld a,(0e018h)		;5861   ; no mientras la nave reaparece
	and a			;5864   ; reapareciendo:...
	jp nz,balas_mueve		;5865   ; ...solo mover
	ld a,(0e080h)		;5868   ; como mucho 0xE080 balas a la vez (0xE092 las que hay)
	ld b,a			;586b   ; el tope
	ld hl,0e092h		;586c   ; las que hay
	ld a,(hl)			;586f
	cp b			;5870   ; en el tope?
	jp nc,balas_mueve		;5871   ; si: solo mover
	ld hl,0e0a4h		;5874   ; el turno: 0xE0A4 recorre los sprites de 4 en 4 (hasta 0x30)
	ld a,(hl)			;5877   ; el turno
	cp 030h		;5878   ; pasado de 0x30?
	jr c,L_587E		;587a   ; no
	ld a,0fch		;587c   ; si: vuelta (0xFC + 4 = 0)
L_587E:
	add a,004h		;587e   ; el siguiente sprite
	ld (hl),a			;5880   ; el turno
	ld b,a			;5881   ; en B
	ld de,0e780h		;5882   ; los sprites...
	add a,e			;5885   ; ...+ el turno
	ld e,a			;5886
	jr nc,L_588A		;5887
	inc d			;5889
L_588A:
	ld a,(0e070h)		;588a   ; solo dispara por encima de y = 0x50 + (0xE070 and 0x3C) / 4
	and 03ch		;588d   ; 0xE070...
	rrca			;588f   ; .../ 4...
	rrca			;5890
	add a,050h		;5891   ; ...+ 0x50
	ld h,a			;5893   ; en H
	ld a,(de)			;5894   ; la y del enemigo
	cp h			;5895   ; por debajo?
	jp nc,balas_mueve		;5896   ; si: no dispara
	ld hl,0e404h		;5899   ; solo volando (estado 0)
	ld a,b			;589c   ; el turno...
	add a,a			;589d   ; ...x 4:...
	add a,a			;589e
	add a,l			;589f   ; ...su objeto, +4
	ld l,a			;58a0
	ld a,(hl)			;58a1   ; el estado
	and 07fh		;58a2   ; sin el espejo
	jp nz,balas_mueve		;58a4   ; no vuela: no dispara
	inc l			;58a7   ; `sub a` deja A = 0: esta comprobacion de +5 (< 11) siempre pasa
	ld a,(hl)			;58a8   ; +5
	sub a			;58a9   ; (A = 0)
	cp 00bh		;58aa   ; menos de 11...
	jr nc,balas_mueve		;58ac   ; ...siempre
	ld a,l			;58ae   ; +11: las balas que le quedan a ese enemigo; sin ninguna, no dispara
	add a,006h		;58af   ; +5 + 6:...
	ld l,a			;58b1   ; ...+11
	ld a,(hl)			;58b2   ; las balas que le quedan
	dec a			;58b3   ; menos una
	jp m,balas_mueve		;58b4   ; no le quedaban
	ld (hl),a			;58b7   ; guardadas
	ld hl,0e092h		;58b8   ; las que hay...
	inc (hl)			;58bb   ; ...+ 1
	ld hl,0e140h		;58bc   ; un hueco en 0xE140 (8 balas de 4 bytes)
L_58BF:
	ld a,(hl)			;58bf   ; libre?
	and a			;58c0
	jr z,L_58C9		;58c1   ; si
	inc l			;58c3   ; la siguiente, 4 bytes mas alla
	inc l			;58c4
	inc l			;58c5
	inc l			;58c6
	jr L_58BF		;58c7   ; sigue
L_58C9:
	ld (hl),001h		;58c9   ; en uso
	push hl			;58cb   ; su sprite (0xE7C0 en adelante) sale de donde el enemigo
	ld bc,00680h		;58cc   ; + 0x680:...
	add hl,bc			;58cf   ; ...su sprite (0xE7C0 + ...)
	ld a,(de)			;58d0   ; la y del enemigo
	ld b,a			;58d1   ; en B
	inc e			;58d2   ; (DE: su x)
	ld (hl),a			;58d3   ; la y de la bala
	inc l			;58d4
	ld a,(de)			;58d5   ; la x del enemigo
	ld c,a			;58d6   ; en C
	ld (hl),a			;58d7   ; la x de la bala
	inc l			;58d8
	push hl			;58d9   ; guardado
	ld d,b			;58da   ; desde el enemigo...
	ld e,c			;58db
	call direccion_a_la_nave		;58dc   ; la direccion hacia la nave, sin las dos de los lados (0x12 pasa a 0x11 y 0 a 0x0E)
	cp 012h		;58df   ; 0x12?
	jr nz,L_58E5		;58e1   ; no
	ld a,011h		;58e3   ; si: 0x11
L_58E5:
	cp 000h		;58e5   ; 0?
	jr nz,L_58EB		;58e7   ; no
	ld a,00eh		;58e9   ; si: 0x0E
L_58EB:
	ld c,a			;58eb   ; C = la direccion
	pop hl			;58ec   ; el sprite, +2
	ld (hl),0c0h		;58ed   ; el dibujo 0xC0 en blanco (0x0E)
	inc l			;58ef   ; +3:...
	ld (hl),00eh		;58f0   ; ...el color
	pop hl			;58f2   ; la bala
	inc l			;58f3   ; +1:...
	ld (hl),c			;58f4   ; ...la direccion
	inc l			;58f5   ; +2
	xor a			;58f6   ; 0
	ld (hl),a			;58f7   ; la fraccion de la y
	inc l			;58f8   ; +3:...
	ld (hl),a			;58f9   ; ...la de la x
balas_mueve:		; Las 8 balas de 0xE140 con su sprite de 0xE7C0
	ld hl,0e140h		;58fa   ; las balas
	ld ix,0e7c0h		;58fd   ; sus sprites
	ld b,008h		;5901   ; 8
L_5903:
	push bc			;5903
	ld a,(hl)			;5904   ; en uso?
	and a			;5905
	jr z,L_590D		;5906   ; no
	push hl			;5908
	call bala_mueve		;5909   ; se mueve
	pop hl			;590c
L_590D:
	ld bc,00004h		;590d   ; la siguiente
	add hl,bc			;5910
	add ix,bc		;5911   ; su sprite
	pop bc			;5913
	djnz L_5903		;5914   ; las 8
	jp balas_cede		;5916   ; y el siguiente cuadro
bala_mueve:		; Una bala: la direccion de +1 y el paso de la tabla 0x9FC0 (velocidad 2), como los enemigos; fuera de la pantalla se libera
	inc hl			;5919   ; +1
	ld a,(hl)			;591a   ; la direccion
	ld c,a			;591b   ; en C
	inc hl			;591c   ; +2: la fraccion de la y
	ld de,09fc0h		;591d   ; la fila de la velocidad 2
	add a,e			;5920   ; + la direccion
	ld e,a			;5921
	ld a,(de)			;5922   ; el paso en y...
	add a,(hl)			;5923   ; ...+ la fraccion...
	add a,008h		;5924   ; ...+ 8
	ld b,a			;5926
	jp m,L_5932		;5927   ; negativo
	cp 010h		;592a   ; 0-15: no llega a un pixel
	jr c,L_5943		;592c   ; los pixeles
	and 0f0h		;592e   ; sigue
	jr L_5934		;5930
L_5932:
	or 00fh		;5932   ; negativo: el nibble alto con signo
L_5934:
	rrca			;5934   ; / 16
	rrca			;5935
	rrca			;5936
	rrca			;5937
	add a,(ix+000h)		;5938   ; + la y
	cp 0c0h		;593b   ; por debajo de y = 0xC0, fuera
	jp nc,L_597D		;593d   ; fuera
	ld (ix+000h),a		;5940   ; la y
L_5943:
	ld a,b			;5943   ; lo que sobra...
	and 00fh		;5944   ; ...0-15...
	sub 008h		;5946   ; ...- 8
	ld (hl),a			;5948   ; en +2
	inc hl			;5949   ; +3: la fraccion de la x
	ld a,e			;594a   ; la direccion + 8:...
	add a,008h		;594b   ; ...la x esta 8 direcciones mas alla...
	and 01fh		;594d
	ld b,a			;594f
	ld a,e			;5950   ; ...en la misma fila
	and 0e0h		;5951
	or b			;5953
	ld e,a			;5954
	ld a,(de)			;5955   ; el paso en x...
	add a,(hl)			;5956   ; ...+ la fraccion...
	add a,008h		;5957   ; ...+ 8
	ld b,a			;5959
	jp m,L_5965		;595a   ; negativo
	cp 010h		;595d   ; 0-15: no llega a un pixel
	jr c,L_5975		;595f   ; sigue
	and 0f0h		;5961   ; los pixeles
	jr L_5967		;5963   ; sigue
L_5965:
	or 00fh		;5965   ; negativo: el nibble alto con signo
L_5967:
	rrca			;5967   ; / 16
	rrca			;5968
	rrca			;5969
	rrca			;596a
	add a,(ix+001h)		;596b   ; + la x
	ld (ix+001h),a		;596e   ; la x
	cp 0bch		;5971   ; a la derecha de x = 0xBC, fuera
	jr nc,bala_fuera		;5973   ; fuera
L_5975:
	ld a,b			;5975   ; lo que sobra...
	and 00fh		;5976   ; ...0-15...
	sub 008h		;5978   ; ...- 8
	ld (hl),a			;597a   ; en +3
	ret			;597b   ; listo
bala_fuera:		; Libera la bala y su sprite; una menos
	dec l			;597c   ; (desde +3)
L_597D:
	dec l			;597d   ; (desde +2)
	dec l			;597e   ; +0
	ld (hl),000h		;597f   ; libre
	ld (ix+000h),0e0h		;5981   ; su sprite fuera
	ld hl,0e092h		;5985   ; las que hay...
	dec (hl)			;5988   ; ...menos una
	ret			;5989   ; listo
direccion_a_la_nave:		; La direccion desde DE (y, x) hasta la nave (con la doble, 7 pixeles mas a la derecha), limitada a 0x0D-0x12: siempre hacia abajo
	push bc			;598a   ; B y C guardados
	ld hl,0e7b4h		;598b   ; la nave
	ld a,(hl)			;598e   ; su y
	inc l			;598f   ; ...
	ld l,(hl)			;5990   ; L = su x
	ld h,a			;5991   ; H = su y
	ld a,(0e028h)		;5992   ; la fase
	dec a			;5995   ; 1: la doble?
	jr nz,L_599C		;5996   ; no
	ld a,l			;5998   ; si: 7 pixeles mas a la derecha
	add a,007h		;5999
	ld l,a			;599b
L_599C:
	ex de,hl			;599c   ; de DE a la nave
	call direccion_a		;599d   ; la direccion
	pop bc			;59a0   ; B y C
	cp 00dh		;59a1   ; menos de 0x0D?
	jr nc,L_59A7		;59a3   ; no
	ld a,00dh		;59a5   ; si: 0x0D
L_59A7:
	cp 013h		;59a7   ; menos de 0x13?
	ret c			;59a9   ; si: lista
	ld a,012h		;59aa   ; si no, 0x12
	ret			;59ac   ; lista

; ----------------------------------------------------------------------
; ===== PUESTA A PUNTO =====
; ----------------------------------------------------------------------
prepara:		; VDP y graficos, las 11 tareas, el campo de estrellas; 0xE002 = 3 y, sin ret, sigue en campo_estrellas: el fondo se hace dos veces
	call vdp_partida		;59ad   ; el VDP en SCREEN 2
	call sprites_fuera		;59b0   ; los sprites fuera
	call monta_graficos		;59b3   ; los graficos
	call colores		;59b6   ; los colores
	call crea_tareas		;59b9   ; las 11 tareas
	call campo_estrellas		;59bc   ; el fondo de estrellas
	ld hl,0e002h		;59bf   ; 0xE002...
	ld (hl),003h		;59c2   ; ...= 3 (y sin ret: sigue abajo, otro campo de estrellas)
campo_estrellas:		; El fondo de estrellas: 30 numeros al azar tirados, una fila de 24 caracteres 0x20-0x27 al azar en 0xEF01, y cada fila siguiente la misma con la fase + 1; luego huecos verticales al azar
	ld b,01eh		;59c4   ; 30 veces...
L_59C6:
	call azar		;59c6   ; ...el azar
	djnz L_59C6		;59c9   ; (solo para moverlo)
	ld hl,0ef01h		;59cb   ; la primera fila
	ld b,018h		;59ce   ; 24 columnas
L_59D0:
	call azar		;59d0   ; caracter 0x20-0x23, o 0x24-0x27 en las columnas impares (las dos capas)
	and 003h		;59d3   ; 0-3...
	add a,020h		;59d5   ; ...+ 0x20
	bit 0,b		;59d7   ; columna par o impar
	jr z,L_59DD		;59d9   ; par: la capa 1
	add a,004h		;59db   ; impar: la capa 2, + 4
L_59DD:
	ld (hl),a			;59dd   ; la casilla
	inc l			;59de   ; la siguiente
	djnz L_59D0		;59df   ; las 24
	ld hl,0ef01h		;59e1   ; 223 casillas: cada una la de arriba con la fase siguiente (0-3), el 0 se queda 0
	ld de,0ef21h		;59e4   ; la fila de debajo
	ld b,0dfh		;59e7   ; 223 casillas
L_59E9:
	push bc			;59e9
	ld a,(hl)			;59ea   ; la de arriba
	and a			;59eb
	jr z,L_59F7		;59ec   ; vacia: vacia
	ld b,a			;59ee   ; en B
	and 0fch		;59ef   ; la capa...
	ld c,a			;59f1   ; ...en C
	inc b			;59f2   ; la fase + 1...
	ld a,b			;59f3
	and 003h		;59f4   ; ...0-3...
	or c			;59f6   ; ...con su capa
L_59F7:
	ld (de),a			;59f7   ; la de debajo
	inc e			;59f8   ; la siguiente
	inc l			;59f9
	pop bc			;59fa
	djnz L_59E9		;59fb   ; las 223
	ld b,018h		;59fd   ; 24 huecos: en una columna al azar, de 3 a 6 filas sin estrella
L_59FF:
	call azar		;59ff   ; al azar
	ld l,a			;5a02   ; en L
	and 003h		;5a03   ; 0-3...
	add a,003h		;5a05   ; ...+ 3: cuantas filas
	ld c,a			;5a07   ; en C
	ld a,l			;5a08
	and 0e0h		;5a09   ; una fila al azar...
	add a,b			;5a0b   ; ...+ la columna
	ld l,a			;5a0c
L_5A0D:
	ld (hl),000h		;5a0d   ; sin estrella
	add a,020h		;5a0f   ; la fila de debajo
	ld l,a			;5a11
	dec c			;5a12   ; las C
	jr nz,L_5A0D		;5a13
	djnz L_59FF		;5a15   ; los 24
	ld hl,0ef01h		;5a17   ; las dos primeras casillas, vacias (ahi va el marcador)
	ld (hl),b			;5a1a   ; (B = 0)
	inc l			;5a1b
	ld (hl),b			;5a1c
	ret			;5a1d   ; listo
nueva_partida:		; Las variables de la partida: fase 0, puntos, naves y la fase 1
	ld hl,0e100h		;5a1e   ; 0xE100...
	ld b,001h		;5a21   ; ...un bloque...
	call borra_bloques		;5a23   ; ...a cero
	xor a			;5a26
	ld (0e028h),a		;5a27   ; la fase 0
	ld (0e0a8h),a		;5a2a   ; 0xE0A8 = 0
	xor a			;5a2d
	ld (0e045h),a		;5a2e   ; 0xE045 = 0
	ld a,003h		;5a31
	ld (0e047h),a		;5a33   ; 0xE047 = 3
	ld a,007h		;5a36
	ld (0e048h),a		;5a38   ; 0xE048 = 7
	ld a,0ffh		;5a3b
	ld (0e046h),a		;5a3d   ; 0xE046 = 0xFF
	ld hl,0e040h		;5a40   ; los puntos (0xE040-0xE043) a cero
	xor a			;5a43
	ld b,004h		;5a44   ; 4 bytes
L_5A46:
	ld (hl),a			;5a46   ; a cero
	inc hl			;5a47
	djnz L_5A46		;5a48
	ld a,001h		;5a4a   ; 1...
	ld (0e044h),a		;5a4c   ; ...en 0xE044
	ld bc,00000h		;5a4f   ; 0xE070-0xE073 y el numero de fase (0xE075) a cero
	ld (0e070h),bc		;5a52   ; 0xE070-0xE071
	ld (0e072h),bc		;5a56   ; 0xE072-0xE073
	xor a			;5a5a
	ld (0e075h),a		;5a5b   ; la fase 0
	ld a,003h		;5a5e   ; 3 naves
	ld (0e00eh),a		;5a60   ; las naves
	call formacion_vacia		;5a63   ; la formacion de cero
	call sin_segunda_nave		;5a66   ; sin la segunda nave
	ld hl,05a75h		;5a69   ; el patron y el color de cada tipo (0xE058): 0x5A75
	ld de,0e058h		;5a6c   ; a 0xE058
	ld bc,00004h		;5a6f   ; 4 colores
	ldir		;5a72
	ret			;5a74   ; listo

; ----------------------------------------------------------------------
; DATOS colores_tipo: El color de cada tipo en la tabla de sprites: 6, 12, 9,
;   5
;   0x5a75..0x5a79  (4 bytes)
DATA_colores_tipo:
	defb 006h,00ch,009h,005h	; 5a75

; ======================================================================
; CODIGO 0x5a79..0x5adc  (99 bytes)
; ======================================================================


formacion_vacia:		; La formacion de cero: 40 enemigos (4 jefes, 16 mariposas, 20 abejas), las x de las casillas y el vaiven parado
	xor a			;5a79
	ld hl,0e014h		;5a7a   ; los jefes...
	ld (hl),a			;5a7d   ; ...las mariposas...
	inc hl			;5a7e
	ld (hl),a			;5a7f
	inc hl			;5a80
	ld (hl),a			;5a81   ; ...y las abejas no pueden atacar
	ld hl,0e330h		;5a82   ; las casillas 0xE300-0xE32F vacias
	ld b,003h		;5a85   ; 3 bloques
	call borra_bloques		;5a87   ; a cero
	ld de,0e32dh		;5a8a   ; las x de los 4 jefes (0x5ADC: 0x48, 0x58, 0x68, 0x78)
	ld hl,05adch		;5a8d   ; las x de los jefes...
	ld bc,00004h		;5a90   ; ...4
	ldir		;5a93
	ld hl,0e332h		;5a95   ; las 4 filas de 10: x = 0x1D, 0x2C... de 15 en 15
	ld c,004h		;5a98   ; 4 filas
L_5A9A:
	ld a,01dh		;5a9a   ; desde 0x1D
	ld b,00ah		;5a9c   ; 10 columnas
L_5A9E:
	ld (hl),a			;5a9e   ; la x
	inc hl			;5a9f
	add a,00fh		;5aa0   ; 15 mas alla
	djnz L_5A9E		;5aa2   ; las 10
	dec c			;5aa4   ; las 4 filas
	jr nz,L_5A9A		;5aa5
	ld a,00fh		;5aa7   ; la y de los jefes: 0x0F; la casilla 4 (la nave capturada) sin y
	ld b,004h		;5aa9   ; los 4 jefes
	ld hl,0e35ah		;5aab   ; sus y
L_5AAE:
	ld (hl),a			;5aae   ; la y
	inc hl			;5aaf
	djnz L_5AAE		;5ab0   ; los 4
	ld (hl),0ffh		;5ab2   ; la casilla 4: 0xFF
	ld hl,0e051h		;5ab4   ; el trozo y el paso del vaiven
	ld (hl),0ffh		;5ab7   ; el trozo: 0xFF
	inc hl			;5ab9
	ld (hl),000h		;5aba   ; el paso: 0
	ld hl,0e010h		;5abc   ; 0xE010-0xE013: 40 vivos, 4 jefes, 16 mariposas, 20 abejas
	ld (hl),028h		;5abf   ; 40 vivos
	inc hl			;5ac1
	ld (hl),004h		;5ac2   ; 4 jefes
	inc hl			;5ac4
	ld (hl),010h		;5ac5   ; 16 mariposas
	inc hl			;5ac7
	ld (hl),014h		;5ac8   ; 20 abejas
	ld de,0e389h		;5aca   ; las columnas del vaiven (0x5AE0 a 0xE389)
	ld hl,05ae0h		;5acd   ; las columnas...
	ld c,008h		;5ad0   ; ...8 bytes
	ldir		;5ad2
	ld hl,0e8c0h		;5ad4   ; 0xE8C0...
	ld b,00ch		;5ad7   ; ...12 bloques...
	jp borra_bloques		;5ad9   ; ...a cero

; ----------------------------------------------------------------------
; DATOS formacion_inicial: Las x de los 4 jefes y las 4 parejas de
;   desplazamiento del vaiven por trozo
;   0x5adc..0x5ae8  (12 bytes)
DATA_formacion_inicial:
	defb 048h,058h,068h,078h,000h,000h,000h,000h,001h,000h,003h,000h	; 5adc  HXhx........

; ======================================================================
; CODIGO 0x5ae8..0x5be5  (253 bytes)
; ======================================================================


sin_segunda_nave:		; El sprite de la segunda nave (0xE7B0) fuera de la pantalla, con su dibujo y blanco
	ld hl,0e7b0h		;5ae8
	ld (hl),0e0h		;5aeb   ; y = 0xE0: fuera
	inc hl			;5aed
	ld (hl),075h		;5aee   ; x = 0x75
	inc hl			;5af0
	ld (hl),000h		;5af1   ; el dibujo 0
	inc hl			;5af3
	ld (hl),00fh		;5af4   ; blanco
	ret			;5af6   ; listo
fase_nueva:		; Una fase: la siguiente de 0xE075 (de la 27 vuelve a la 24: las cuatro ultimas se repiten); cada cuarta, la de desafio (0x5C85); si no, los 6 bytes de la tabla 0x5C0D
	xor a			;5af7
	ld (0e4d4h),a		;5af8   ; la posicion de la lista
	ld (0e4dch),a		;5afb   ; la cuenta de la oleada
	ld (0e4d7h),a		;5afe   ; nadie volando
	ld (0e091h),a		;5b01   ; el turno de los jefes
	ld (0e0a0h),a		;5b04   ; 0xE0A0...
	ld (0e0a1h),a		;5b07   ; ...y 0xE0A1 a 0
	ld hl,0e08ch		;5b0a   ; 0xE00D = 1: entrando
	ld (hl),a			;5b0d   ; 0xE08C = 0
	inc hl			;5b0e
	ld (hl),a			;5b0f   ; 0xE08D = 0: los segundos
	inc a			;5b10   ; 1
	ld (0e00dh),a		;5b11
	ld hl,0e08eh		;5b14   ; las cuentas del ritmo:...
	ld (hl),a			;5b17   ; ...jefes 1...
	inc l			;5b18
	ld (hl),018h		;5b19   ; ...mariposas 0x18...
	inc l			;5b1b
	ld (hl),020h		;5b1c   ; ...abejas 0x20
	ld hl,0e075h		;5b1e   ; 0xE075 + 1, y pasada la 0x1A vuelve a la 0x17
	ld a,(hl)			;5b21   ; la fase
	ld c,a			;5b22   ; en C
	inc a			;5b23   ; la siguiente
	cp 01bh		;5b24   ; menos de 0x1B?
	jr c,L_5B2A		;5b26   ; si
	ld a,017h		;5b28   ; si no, la 0x17
L_5B2A:
	ld (hl),a			;5b2a   ; guardada
	ld a,c			;5b2b   ; (fase + 2) and 3 = 0: fases 3, 7, 11...: de desafio
	inc a			;5b2c   ; la fase + 2...
	inc a			;5b2d
	and 003h		;5b2e   ; ...multiplo de 4?
	jp z,fase_desafio		;5b30   ; si: la de desafio
	ld a,c			;5b33   ; la fila de la tabla sin contar las de desafio: fase - (fase + 1) / 4, x 6
	inc a			;5b34   ; (fase + 1)...
	srl a		;5b35   ; .../ 4...
	srl a		;5b37
	neg		;5b39   ; ...en negativo...
	add a,c			;5b3b   ; ...+ la fase
	add a,a			;5b3c   ; x 2...
	ld c,a			;5b3d
	add a,a			;5b3e   ; ...x 4...
	add a,c			;5b3f   ; ...+ x 2: x 6
	ld hl,05c0dh		;5b40   ; la tabla de fases
	add a,l			;5b43
	ld l,a			;5b44
	jr nc,L_5B48		;5b45
	inc h			;5b47
L_5B48:
	ld a,c			;5b48   ; la fila x 6...
	ld (0e08bh),a		;5b49   ; ...en 0xE08B
	call nibbles		;5b4c   ; byte 1: el juego de oleadas (0x5C07), si acelera con la orden 0x8A (0xE4DD) y cuantos de mas (0xE4D5)
	ld c,a			;5b4f   ; en C
	and 00eh		;5b50   ; los bits 1-3...
	rrca			;5b52   ; ...x 2...
	ex de,hl			;5b53   ; (la tabla aparte)
	ld hl,05c07h		;5b54   ; ...en la de los juegos de oleadas
	add a,l			;5b57
	ld l,a			;5b58
	jr nc,L_5B5C		;5b59
	inc h			;5b5b
L_5B5C:
	ld a,(hl)			;5b5c   ; el juego
	inc hl			;5b5d
	ld h,(hl)			;5b5e
	ld l,a			;5b5f
	ld (0e4d0h),hl		;5b60   ; en 0xE4D0
	ex de,hl			;5b63   ; la tabla de fases
	ld a,c			;5b64   ; el bit 0...
	and 001h		;5b65
	ld (0e4ddh),a		;5b67   ; ...en 0xE4DD
	ld a,b			;5b6a   ; el nibble bajo...
	ld (0e4d5h),a		;5b6b   ; ...en 0xE4D5
	call nibbles		;5b6e   ; byte 2: las bases del ritmo de las abejas (0xE087) y de las mariposas (0xE089), x 3
	ld c,a			;5b71   ; el alto...
	add a,a			;5b72   ; ...x 3...
	add a,c			;5b73
	ld (0e087h),a		;5b74   ; ...para las abejas
	ld a,b			;5b77   ; el bajo...
	add a,a			;5b78   ; ...x 3...
	add a,b			;5b79
	ld (0e089h),a		;5b7a   ; ...para las mariposas
	call nibbles		;5b7d   ; byte 3: la de las balas (0xE094, x 4) y la de los jefes (0xE083, x 3)
	add a,a			;5b80   ; el alto x 4...
	add a,a			;5b81
	ld (0e094h),a		;5b82   ; ...para las balas
	ld a,b			;5b85   ; el bajo...
	add a,a			;5b86   ; ...x 3...
	add a,b			;5b87
	ld (0e083h),a		;5b88   ; ...para los jefes
	call nibbles		;5b8b   ; byte 4: 0xE085 (bit 3: velocidad 2 en las rutas), 0xE123 (el rayo), 0xE084 (con cuantos vivos se ponen a atacar todos)
	ld c,a			;5b8e   ; el alto...
	and 008h		;5b8f   ; ...bit 3...
	ld (0e085h),a		;5b91   ; ...en 0xE085
	ld a,c			;5b94   ; bits 0-2...
	and 007h		;5b95
	ld (0e123h),a		;5b97   ; ...en 0xE123
	ld a,b			;5b9a   ; el bajo...
	ld (0e084h),a		;5b9b   ; ...en 0xE084
	call nibbles		;5b9e   ; byte 5: balas a la vez (0xE095) y 0xE096 (1: un enemigo se transforma)
	ld (0e095h),a		;5ba1   ; el alto en 0xE095
	ld a,b			;5ba4   ; el bajo...
	ld (0e096h),a		;5ba5   ; ...en 0xE096
	call nibbles		;5ba8   ; byte 6: 0xE0AA y la velocidad de las estrellas (0xE060)
	ld (0e0aah),a		;5bab   ; el alto en 0xE0AA
	ld a,b			;5bae   ; el bajo...
	ld (0e060h),a		;5baf   ; ...la velocidad de las estrellas...
	ld (0e063h),a		;5bb2   ; ...y la de siempre
	ld a,(0e075h)		;5bb5   ; las rutas de la transformacion: uno de los 3 juegos de 0x5BE5 segun la fase
	inc a			;5bb8   ; (fase + 1)...
	srl a		;5bb9   ; .../ 4...
	srl a		;5bbb
	dec a			;5bbd   ; ...- 1
L_5BBE:
	cp 003h		;5bbe   ; menos de 3?
	jr c,L_5BC6		;5bc0   ; si
	sub 003h		;5bc2   ; si no, - 3...
	jr L_5BBE		;5bc4   ; ...otra vez
L_5BC6:
	ld b,a			;5bc6   ; el juego...
	add a,a			;5bc7   ; ...x 6
	add a,b			;5bc8
	add a,a			;5bc9
	ld hl,05be5h		;5bca   ; los juegos
	add a,l			;5bcd
	ld l,a			;5bce
	jr nc,L_5BD2		;5bcf
	inc h			;5bd1
L_5BD2:
	ld a,b			;5bd2   ; (el juego)
	ld de,0e098h		;5bd3   ; a 0xE098
	ld bc,00006h		;5bd6   ; 6 bytes: 3 rutas
	ldir		;5bd9
	call enemigo_desafio		;5bdb   ; los dibujos del enemigo transformado: los de un desafio (0x95C6) con A = el juego (0-2)
	ld hl,04cb8h		;5bde   ; las listas de entrada de las fases normales
	ld (0e09eh),hl		;5be1   ; en 0xE09E
	ret			;5be4   ; listo

; ----------------------------------------------------------------------
; DATOS rutas_transforma: 3 juegos de 3 rutas (0xE098-0xE09D): la del enemigo
;   que sale a transformarse y las de los dos que salen de el
;   0x5be5..0x5bf7  (18 bytes)
DATA_rutas_transforma:
	defb 06dh,08ch,093h,08ch,096h,08ch,0abh,08ch,0cfh,08ch,0e2h,08ch,0f2h,08ch,015h,08dh	; 5be5  m...............
	defb 02bh,08dh	; 5bf5

; ======================================================================
; CODIGO 0x5bf7..0x5c07  (16 bytes)
; ======================================================================


nibbles:		; Lee un byte de (HL) y lo parte: A = los 4 bits altos, B = los bajos
	ld a,(hl)			;5bf7   ; el byte
	inc hl			;5bf8   ; avanza
	ld b,a			;5bf9   ; en B
	and 0f0h		;5bfa   ; los 4 bits altos...
	rrca			;5bfc   ; ...abajo
	rrca			;5bfd
	rrca			;5bfe
	rrca			;5bff
	ex af,af'			;5c00   ; el alto, a un lado
	ld a,b			;5c01   ; el byte...
	and 00fh		;5c02   ; ...los 4 bits bajos...
	ld b,a			;5c04   ; ...en B
	ex af,af'			;5c05   ; A = el alto
	ret			;5c06   ; listo

; ----------------------------------------------------------------------
; DATOS juegos_oleadas: Los 3 juegos de oleadas: 0x4C36, 0x4C5E, 0x4C86
;   0x5c07..0x5c0d  (6 bytes)
DATA_juegos_oleadas:
	defb 036h,04ch,05eh,04ch,086h,04ch	; 5c07

; ----------------------------------------------------------------------
; DATOS tabla_fases: 20 fases normales x 6 bytes de nibbles (lo lee 0x5B4C):
;   cada vez mas deprisa, mas balas y mas enemigos de mas
;   0x5c0d..0x5c85  (120 bytes)
DATA_tabla_fases:
	defb 040h,000h,000h,046h,000h,004h,080h,011h,000h,047h,020h,004h,001h,021h,011h,037h	; 5c0d  @..F.....G ..!.7
	defb 021h,0b5h,081h,032h,011h,038h,021h,0b5h,041h,042h,021h,038h,021h,0b5h,011h,052h	; 5c1d  !..2.8!.AB!8!..R
	defb 022h,0b9h,021h,0d6h,092h,063h,022h,0a9h,031h,0d6h,040h,011h,010h,0b7h,001h,0d6h	; 5c2d  ".!..c".1.@.....
	defb 012h,064h,032h,0a7h,031h,0e7h,093h,076h,032h,0a8h,041h,0e7h,053h,076h,032h,0a8h	; 5c3d  .d2.1..v2.A.Sv2.
	defb 041h,0e7h,013h,087h,042h,0a9h,041h,0b8h,094h,087h,042h,0a9h,061h,0b8h,050h,022h	; 5c4d  A...B.A...B.a.P"
	defb 011h,0b7h,021h,0b8h,013h,088h,052h,09ah,061h,0d8h,094h,088h,052h,09ah,061h,0d8h	; 5c5d  ..!...R.a...R.a.
	defb 054h,088h,052h,09ch,061h,0d8h,013h,098h,062h,09ch,071h,0e8h,094h,099h,062h,09ch	; 5c6d  T.R.a...b.q...b.
	defb 071h,0e8h,054h,099h,062h,09ch,071h,0e8h	; 5c7d  q.T.b.q.

; ======================================================================
; CODIGO 0x5c85..0x5ccf  (74 bytes)
; ======================================================================


fase_desafio:		; Fase de desafio: 0xE00D = 3, una de las 8 (0xE071 / 4) con su enemigo (0x5CCF, para 0x95C6), sus rutas (0x5D0B) y su lista (0x5CD7)
	ld hl,0e00dh		;5c85   ; 0xE00D...
	ld (hl),003h		;5c88   ; ...= 3: el desafio
	ld a,01eh		;5c8a   ; 30...
	ld (0e0a2h),a		;5c8c   ; ...en 0xE0A2
	ld a,(0e071h)		;5c8f   ; 0xE071...
	srl a		;5c92   ; .../ 4...
	srl a		;5c94
	ld c,a			;5c96   ; ...en C
	and 007h		;5c97   ; cual de los 8...
	ld b,a			;5c99   ; ...en B
	ld hl,05ccfh		;5c9a   ; los enemigos de cada desafio
	add a,l			;5c9d
	ld l,a			;5c9e
	jr nc,L_5CA2		;5c9f
	inc h			;5ca1
L_5CA2:
	ld a,(hl)			;5ca2   ; el suyo
	push bc			;5ca3
	call enemigo_desafio		;5ca4   ; sus dibujos
	pop bc			;5ca7
	ld a,b			;5ca8   ; el desafio...
	add a,a			;5ca9   ; ...x 2
	ld hl,05d0bh		;5caa   ; sus rutas
	add a,l			;5cad
	ld l,a			;5cae
	jr nc,L_5CB2		;5caf
	inc h			;5cb1
L_5CB2:
	ld a,(hl)			;5cb2   ; las suyas...
	inc hl			;5cb3
	ld h,(hl)			;5cb4
	ld l,a			;5cb5
	ld (0e4d0h),hl		;5cb6   ; ...en 0xE4D0
	ld hl,05cd7h		;5cb9   ; la lista de los desafios...
	ld (0e09eh),hl		;5cbc   ; ...en 0xE09E
	ld a,c			;5cbf   ; 0xE0AA: 0x0B + la mitad del numero, o 0x0E a partir de la sexta vuelta
	cp 006h		;5cc0   ; 6 o mas?
	ld a,003h		;5cc2   ; 3
	jr nc,L_5CC9		;5cc4   ; si
	ld a,b			;5cc6   ; no: el desafio...
	srl a		;5cc7   ; .../ 2
L_5CC9:
	add a,00bh		;5cc9   ; + 0x0B...
	ld (0e0aah),a		;5ccb   ; ...el premio en 0xE0AA
	ret			;5cce   ; listo

; ----------------------------------------------------------------------
; DATOS enemigos_desafio: El enemigo (A de 0x95C6) de cada uno de los 8
;   desafios
;   0x5ccf..0x5cd7  (8 bytes)
DATA_enemigos_desafio:
	defb 005h,006h,003h,000h,007h,001h,002h,004h	; 5ccf  ........

; ----------------------------------------------------------------------
; DATOS lista_desafio: La lista de entrada de los desafios (0xE09E): quien
;   entra por cada lado en cada oleada
;   0x5cd7..0x5d0b  (52 bytes)
DATA_lista_desafio:
	defb 0ffh,0fch,0c0h,0c0h,0c0h,0c0h,0c0h,0c0h,0c0h,0c0h,0ffh,0f1h,0c0h,000h,0c0h,000h	; 5cd7  ................
	defb 0c0h,000h,0c0h,000h,0ffh,0f1h,0c0h,0c0h,0c0h,0c0h,0c0h,0c0h,0c0h,0c0h,0ffh,0f0h	; 5ce7  ................
	defb 0c0h,0c0h,0c0h,0c0h,0c0h,0c0h,0c0h,0c0h,0ffh,0f0h,0c0h,0c0h,0c0h,0c0h,0c0h,0c0h	; 5cf7  ................
	defb 0c0h,0c0h,0ffh,0feh	; 5d07

; ----------------------------------------------------------------------
; DATOS rutas_desafio: Las 8 juegos de rutas de los desafios: 0x5D1B, 0x5D43,
;   0x5D6B... (8 x 40 bytes)
;   0x5d0b..0x5d1b  (16 bytes)
DATA_rutas_desafio:
	defb 01bh,05dh,043h,05dh,06bh,05dh,093h,05dh,0bbh,05dh,0e3h,05dh,00bh,05eh,033h,05eh	; 5d0b  .]C]k].].].].^3^

; ----------------------------------------------------------------------
; DATOS oleadas_desafio: Las oleadas de los 8 desafios, 5 por desafio, como
;   las de 0x4C36
;   0x5d1b..0x5e5b  (320 bytes)
DATA_oleadas_desafio:
	defb 008h,000h,040h,08dh,000h,040h,08dh,080h,008h,008h,052h,08dh,000h,052h,08dh,000h	; 5d1b  ..@..@....R..R..
	defb 008h,008h,052h,08dh,080h,052h,08dh,080h,008h,008h,040h,08dh,000h,040h,08dh,000h	; 5d2b  ..R..R....@..@..
	defb 008h,008h,040h,08dh,080h,040h,08dh,080h,008h,000h,06ah,08dh,000h,06ah,08dh,080h	; 5d3b  ..@..@....j..j..
	defb 008h,000h,081h,08dh,000h,081h,08dh,080h,008h,000h,081h,08dh,000h,081h,08dh,080h	; 5d4b  ................
	defb 008h,008h,06ah,08dh,000h,06ah,08dh,000h,008h,008h,06ah,08dh,080h,06ah,08dh,080h	; 5d5b  ..j..j....j..j..
	defb 008h,008h,091h,08dh,000h,0a8h,08dh,000h,008h,000h,0bfh,08dh,000h,0bfh,08dh,080h	; 5d6b  ................
	defb 008h,000h,0bfh,08dh,000h,0bfh,08dh,080h,008h,008h,091h,08dh,000h,0a8h,08dh,000h	; 5d7b  ................
	defb 008h,008h,091h,08dh,080h,0a8h,08dh,080h,008h,000h,0e0h,08dh,000h,0dbh,08dh,080h	; 5d8b  ................
	defb 008h,008h,0feh,08dh,000h,0feh,08dh,000h,008h,008h,0feh,08dh,080h,0feh,08dh,080h	; 5d9b  ................
	defb 008h,000h,0e0h,08dh,000h,0dbh,08dh,080h,008h,000h,0dbh,08dh,000h,0e0h,08dh,080h	; 5dab  ................
	defb 008h,008h,02fh,08eh,000h,02fh,08eh,000h,008h,008h,057h,08eh,000h,057h,08eh,000h	; 5dbb  ../../....W..W..
	defb 008h,008h,057h,08eh,080h,057h,08eh,080h,008h,008h,02fh,08eh,000h,02fh,08eh,000h	; 5dcb  ..W..W..../../..
	defb 008h,008h,02fh,08eh,080h,02fh,08eh,080h,008h,008h,07ah,08eh,000h,07ah,08eh,000h	; 5ddb  ../../....z..z..
	defb 008h,000h,09fh,08eh,000h,09fh,08eh,080h,008h,000h,09fh,08eh,000h,09fh,08eh,080h	; 5deb  ................
	defb 008h,008h,07ah,08eh,000h,07ah,08eh,000h,008h,008h,07ah,08eh,080h,07ah,08eh,080h	; 5dfb  ..z..z....z..z..
	defb 008h,008h,0bdh,08eh,000h,0bdh,08eh,000h,008h,008h,0d9h,08eh,000h,0d9h,08eh,000h	; 5e0b  ................
	defb 008h,008h,0d9h,08eh,080h,0d9h,08eh,080h,008h,008h,0bdh,08eh,000h,0bdh,08eh,000h	; 5e1b  ................
	defb 008h,008h,0bdh,08eh,080h,0bdh,08eh,080h,008h,008h,0f5h,08eh,000h,0f5h,08eh,000h	; 5e2b  ................
	defb 008h,008h,009h,08fh,000h,009h,08fh,000h,008h,008h,009h,08fh,080h,009h,08fh,080h	; 5e3b  ................
	defb 008h,008h,0f5h,08eh,000h,0f5h,08eh,000h,008h,008h,0f5h,08eh,080h,0f5h,08eh,080h	; 5e4b  ................

; ======================================================================
; CODIGO 0x5e5b..0x5f0f  (180 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== TAREA 9: EL RITMO, SEGUN EL TIEMPO Y LOS QUE QUEDAN =====
; ----------------------------------------------------------------------
ritmo_cede:		; Cede el cuadro y vuelve a empezar
	call cede		;5e5b   ; un cuadro
ritmo:		; Tarea 9: cuenta los segundos de la fase (0xE08D, hasta 255) y, segun el tiempo y los vivos, pone cada cuanto ataca cada tipo, las balas de cada uno, desde las bases que dejo la tabla de fases
	ld hl,0e08ch		;5e5e   ; 60 cuadros = un segundo
	ld a,(hl)			;5e61   ; los cuadros
	inc a			;5e62   ; uno mas
	cp 03ch		;5e63   ; 60?
	jr c,L_5E70		;5e65   ; no
	inc hl			;5e67   ; los segundos
	ld a,(hl)			;5e68
	inc a			;5e69   ; uno mas...
	jr nz,L_5E6D		;5e6a   ; ...sin pasar de 255
	dec a			;5e6c   ; (se queda en 255)
L_5E6D:
	ld (hl),a			;5e6d   ; los segundos
	xor a			;5e6e   ; los cuadros...
	dec hl			;5e6f   ; ...a 0
L_5E70:
	ld (hl),a			;5e70   ; los cuadros
	inc hl			;5e71   ; los segundos
	ld c,(hl)			;5e72   ; el tramo de tiempo: menos de 30 s, menos de 60, mas
	ld a,c			;5e73   ; en C
	ld b,000h		;5e74   ; tramo 0
	cp 01eh		;5e76   ; menos de 30 s?
	jr c,L_5E80		;5e78   ; si
	inc b			;5e7a   ; tramo 1
	cp 03ch		;5e7b   ; menos de 60 s?
	jr c,L_5E80		;5e7d   ; si
	inc b			;5e7f   ; tramo 2
L_5E80:
	ld de,0e087h		;5e80   ; cada cuanto baja una abeja (0xE086): tabla 0x5F0F desde la base 0xE087
	ld hl,05f0fh		;5e83   ; la tabla de las abejas
	call por_tabla		;5e86   ; a 0xE086
	ld de,0e089h		;5e89   ; cada cuanto baja una mariposa (0xE088): tabla 0x5F2D desde 0xE089
	ld hl,05f2dh		;5e8c   ; la tabla de las mariposas
	call por_tabla		;5e8f   ; a 0xE088
	ld a,c			;5e92   ; cuantos pueden volar a la vez (0xE08A): 0x5F4B, uno mas pasados 40 s
	ld b,000h		;5e93   ; tramo 0
	cp 028h		;5e95   ; menos de 40 s?
	jr c,L_5E9A		;5e97   ; si
	inc b			;5e99   ; tramo 1
L_5E9A:
	ld de,0e08bh		;5e9a   ; desde 0xE08B
	ld hl,05f4bh		;5e9d   ; la tabla de a la vez
	call por_tabla		;5ea0   ; a 0xE08A
	ld a,(0e010h)		;5ea3   ; el tramo por los vivos (0xE010): 30 o mas, 20, 10, menos
	ld b,000h		;5ea6   ; tramo 0
	cp 014h		;5ea8   ; 20 o mas?
	jr nc,L_5EB5		;5eaa   ; si
	inc b			;5eac   ; tramo 2
	inc b			;5ead
	cp 00ah		;5eae   ; 10 o mas?
	jr nc,L_5EBA		;5eb0   ; si
	inc b			;5eb2   ; tramo 3
	jr L_5EBA		;5eb3   ; sigue
L_5EB5:
	cp 01eh		;5eb5   ; 30 o mas?
	jr nc,L_5EBA		;5eb7   ; si: tramo 0
	inc b			;5eb9   ; tramo 1
L_5EBA:
	ld de,0e094h		;5eba   ; las balas de cada enemigo (0xE093, su +11, lo gasta 0x58AE): 0x5F73 desde 0xE094
	ld hl,05f73h		;5ebd   ; la tabla de las balas
	call por_tabla		;5ec0   ; a 0xE093
	ld a,(0e00dh)		;5ec3   ; balas a la vez (0xE080): 8 mientras entran; despues 0xE095
	dec a			;5ec6   ; 1: entrando?
	ld a,008h		;5ec7   ; 8
	jr nz,L_5ECE		;5ec9   ; si
	ld a,(0e095h)		;5ecb   ; no: las de la fase
L_5ECE:
	ld (0e080h),a		;5ece   ; el tope de balas
	dec b			;5ed1   ; el tramo - 1...
	jp p,L_5ED7		;5ed2   ; ...positivo
	ld b,000h		;5ed5   ; si no, 0
L_5ED7:
	ld de,0e083h		;5ed7   ; cada cuanto baja un jefe (0xE082): 0x5F93 desde 0xE083
	ld hl,05f93h		;5eda   ; la tabla de los jefes
	call por_tabla		;5edd   ; a 0xE082
	ld a,(0e017h)		;5ee0   ; con pocos vivos (0xE084 o menos), todos al ataque: 0xE00D = 2 y 7 volando a la vez
	and a			;5ee3   ; sin nave:...
	jp nz,ritmo_cede		;5ee4   ; ...nada mas
	ld hl,0e010h		;5ee7   ; los vivos
	ld a,(0e084h)		;5eea   ; el limite...
	cp (hl)			;5eed   ; ...menor que los vivos?
	jp c,ritmo_cede		;5eee   ; si: nada mas
	ld hl,0e00dh		;5ef1
	ld a,(hl)			;5ef4   ; 0xE00D...
	dec a			;5ef5   ; ...1: entrando?...
	jp z,ritmo_cede		;5ef6   ; ...nada mas
	ld a,002h		;5ef9   ; 2:...
	ld (hl),a			;5efb   ; ...todos al ataque
	ld a,007h		;5efc   ; 7...
	ld (0e08ah),a		;5efe   ; ...volando a la vez
	jp ritmo_cede		;5f01   ; y el siguiente cuadro
por_tabla:		; (DE - 1) = la tabla HL en (DE) + B
	ld a,(de)			;5f04   ; la base...
	add a,b			;5f05   ; ...+ el tramo...
	add a,l			;5f06   ; ...+ la tabla
	ld l,a			;5f07
	jr nc,L_5F0B		;5f08
	inc h			;5f0a
L_5F0B:
	ld a,(hl)			;5f0b   ; el valor
	dec de			;5f0c   ; (DE - 1)
	ld (de),a			;5f0d   ; en su sitio
	ret			;5f0e   ; listo

; ----------------------------------------------------------------------
; DATOS ritmo_abejas: Cada cuantos cuadros (x 2) baja una abeja: 30 valores,
;   de 0x60 a 0x10
;   0x5f0f..0x5f2d  (30 bytes)
DATA_ritmo_abejas:
	defb 060h,050h,040h,050h,040h,030h,050h,030h,030h,040h,030h,020h,040h,020h,020h,030h	; 5f0f  `P@P@0P00@0 @  0
	defb 030h,020h,030h,020h,010h,020h,020h,010h,020h,010h,010h,010h,010h,010h	; 5f1f  0 0 .  . .....

; ----------------------------------------------------------------------
; DATOS ritmo_mariposas: Cada cuantos cuadros baja una mariposa: 30 valores,
;   de 0x90 a 0x20
;   0x5f2d..0x5f4b  (30 bytes)
DATA_ritmo_mariposas:
	defb 090h,070h,050h,080h,060h,040h,070h,050h,040h,060h,040h,030h,050h,030h,030h,040h	; 5f2d  .pP.`@pP@`@0P00@
	defb 030h,030h,040h,020h,020h,030h,030h,020h,030h,020h,020h,020h,020h,020h	; 5f3d  00@  00 0     

; ----------------------------------------------------------------------
; DATOS a_la_vez: Cuantos vuelan a la vez: 40 valores, de 2 a 7
;   0x5f4b..0x5f73  (40 bytes)
DATA_a_la_vez:
	defb 002h,002h,002h,003h,002h,003h,002h,003h,003h,003h,003h,003h,003h,004h,002h,003h	; 5f4b  ................
	defb 003h,004h,004h,004h,004h,005h,004h,005h,004h,005h,002h,003h,004h,006h,005h,006h	; 5f5b  ................
	defb 005h,006h,005h,007h,005h,007h,005h,007h	; 5f6b  ........

; ----------------------------------------------------------------------
; DATOS balas_fase: Cuantas balas puede disparar cada enemigo que baja
;   (0xE093): 32 valores, de 1 a 4
;   0x5f73..0x5f93  (32 bytes)
DATA_balas_fase:
	defb 001h,001h,002h,002h,001h,002h,002h,002h,001h,002h,002h,003h,002h,002h,002h,003h	; 5f73  ................
	defb 002h,002h,003h,003h,002h,002h,003h,004h,002h,003h,003h,004h,003h,003h,003h,004h	; 5f83  ................

; ----------------------------------------------------------------------
; DATOS ritmo_jefes: Cada cuanto baja un jefe: 9 valores (7, 5, 3, 6, 4, 2, 5,
;   3, 2): base 0xE083 + el tramo de vivos
;   0x5f93..0x5f9c  (9 bytes)
DATA_ritmo_jefes:
	defb 007h,005h,003h,006h,004h,002h,005h,003h,002h	; 5f93  .........

; ----------------------------------------------------------------------
; DATOS rutas_sueltas: Rutas de bajada en bytes de ordenes (0x80-0x8F) y
;   pasos; todas acaban saltando (0x82) a 0x5FEE, la de bajar de largo;
;   0x5FF8, la de la nave capturada
;   0x5f9c..0x6000  (100 bytes)
DATA_rutas_sueltas:
	defb 089h,008h,086h,008h,087h,070h,088h,002h,003h,003h,0c7h,048h,0c9h,004h,08ah,0c8h	; 5f9c  .....p.....H....
	defb 004h,082h,0eeh,05fh,089h,008h,086h,008h,087h,080h,088h,002h,003h,003h,058h,058h	; 5fac  ..._..........XX
	defb 080h,058h,0c9h,007h,081h,08ah,0c8h,007h,082h,0eeh,05fh,089h,00fh,086h,050h,087h	; 5fbc  .X........_...P.
	defb 0f1h,088h,002h,050h,0c2h,006h,00ah,0c4h,050h,08ah,0cbh,027h,082h,0eeh,05fh,089h	; 5fcc  ...P....P..'.._.
	defb 00fh,086h,040h,087h,0f1h,088h,002h,058h,0c3h,006h,0c5h,04fh,08ah,0cch,024h,082h	; 5fdc  ..@....X...O..$.
	defb 0eeh,05fh,084h,002h,085h,000h,084h,001h,084h,003h,084h,005h,084h,00eh,01eh,088h	; 5fec  ._..............
	defb 001h,082h,0eeh,05fh	; 5ffc

; ----------------------------------------------------------------------
; ESPEJO 0x6000..0x8000  (8192 bytes): la mitad de 0x4000 vista otra vez (el cartucho no decodifica la A13)
; ----------------------------------------------------------------------
	org 0x08000

; ======================================================================
; CODIGO 0x8000..0x8155  (341 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== TAREA 3: EL LETRERO DE LA FASE Y LAS INSIGNIAS =====
; ----------------------------------------------------------------------
letrero_cede:		; Cede el cuadro y vuelve a empezar
	call cede		;8000   ; un cuadro
letrero:		; Tarea 3: con 0xE074 = 0xFF empieza una fase: cuenta, pone STAGE N o CHALLENGING STAGE y las insignias; luego descuenta 0xE074 y al llegar a 0 borra el letrero
	ld hl,0e074h		;8003   ; la cuenta del letrero
	ld a,(hl)			;8006
	and a			;8007   ; 0: nada
	jr z,letrero_cede		;8008
	cp 0ffh		;800a   ; 0xFF:...
	jr z,letrero_fase		;800c   ; ...fase nueva
	dec a			;800e   ; menos uno
	ld (hl),a			;800f
	jr nz,letrero_cede		;8010   ; aun no
	ld hl,08175h		;8012   ; llegado a 0: el letrero...
	call texto_borra		;8015   ; ...borrado
	jr letrero_cede		;8018   ; y el siguiente cuadro
letrero_fase:		; Fase nueva: 120 cuadros de letrero; espera 60 y borra las insignias viejas
	ld (hl),078h		;801a   ; 120 cuadros de letrero
	ld b,03ch		;801c   ; 60 cuadros...
L_801E:
	push bc			;801e
	call cede		;801f   ; ...de espera
	pop bc			;8022
	djnz L_801E		;8023   ; los 60
	call borra_insignias		;8025   ; fuera las insignias
	ld hl,0e071h		;8028   ; el numero de fase: 0xE070-0xE071 en binario...
	inc (hl)			;802b   ; + 1...
	jr nz,L_8031		;802c   ; ...sin acarreo
	dec hl			;802e   ; el byte alto...
	inc (hl)			;802f   ; ...+ 1
	inc hl			;8030
L_8031:
	ld c,(hl)			;8031   ; ...y 0xE072-0xE073 en BCD
	inc hl			;8032   ; 0xE072...
	inc hl			;8033   ; ...0xE073
	ld a,(hl)			;8034   ; la cifra baja...
	add a,001h		;8035   ; ...+ 1...
	daa			;8037   ; ...en BCD
	ld (hl),a			;8038
	dec hl			;8039   ; 0xE072
	ld a,(hl)			;803a   ; la alta...
	adc a,000h		;803b   ; ...con el acarreo...
	daa			;803d   ; ...en BCD
	ld (hl),a			;803e
	ld a,c			;803f   ; cada cuarta fase es de desafio
	inc a			;8040   ; (fase + 1)...
	and 003h		;8041   ; ...multiplo de 4?...
	jr z,letrero_desafio		;8043   ; ...el desafio
	ld hl,0816dh		;8045   ; STAGE y su numero (3 cifras en 0x198E)
	call texto		;8048   ; a la pantalla
	ld hl,0198eh		;804b   ; en la VRAM 0x198E
	ld de,0e072h		;804e   ; el numero en BCD
	ld bc,00203h		;8051   ; 2 bytes, 3 cifras
	call cifras_grandes		;8054   ; en grande
	jr insignias		;8057   ; y las insignias
letrero_desafio:		; CHALLENGING STAGE con su musica (0xE268, 0xE270, 0xE278)
	ld a,001h		;8059   ; la musica...
	ld (0e268h),a		;805b   ; ...por los tres...
	ld (0e270h),a		;805e
	ld (0e278h),a		;8061   ; ...canales
	ld hl,08175h		;8064   ; CHALLENGING STAGE
	call texto		;8067   ; a la pantalla
	ld a,078h		;806a   ; 120 cuadros...
	ld (0e074h),a		;806c   ; ...de letrero
insignias:		; Las insignias de la fase abajo a la derecha: el numero se parte en 50, 30, 20, 10, 5 y 1 (de mayor a menor, tabla 0x8155), una cada 8 cuadros con su sonido (0xE280)
	ld a,(0e071h)		;806f   ; la fase (binario, byte bajo)
	ld c,a			;8072   ; en C: lo que falta
	ld hl,01a19h		;8073   ; abajo a la derecha
L_8076:
	ld b,006h		;8076   ; 6 insignias, de la mas grande
L_8078:
	ld de,08155h		;8078   ; la insignia mas grande que quepa en lo que falta
	ld a,b			;807b   ; la insignia...
	dec a			;807c   ; ...- 1...
	add a,a			;807d   ; ...x 4
	add a,a			;807e
	add a,e			;807f
	ld e,a			;8080
	jr nc,L_8084		;8081
	inc d			;8083
L_8084:
	ld a,(de)			;8084   ; su valor
	cp c			;8085   ; menor que lo que falta?
	jr c,L_808F		;8086   ; si: cabe
	jr z,L_808F		;8088   ; igual: cabe
	djnz L_8078		;808a   ; la siguiente, mas pequena
	jp letrero_cede		;808c   ; no queda nada
L_808F:
	sub c			;808f   ; se resta y suena
	neg		;8090   ; lo que falta...
	ld c,a			;8092   ; ...en C
	ld a,001h		;8093   ; el sonido...
	ld (0e280h),a		;8095   ; ...de la insignia
	inc de			;8098   ; su ancho (1 o 2 caracteres); si no cabe en la fila, a la siguiente fila
	ld a,(de)			;8099   ; el ancho
	ld b,a			;809a   ; en B
	add a,l			;809b   ; + la columna...
	and 010h		;809c   ; ...se pasa?
	jr nz,L_80A8		;809e   ; no
	ld a,l			;80a0   ; si: la fila...
	and 0e0h		;80a1   ; ...de abajo...
	or 019h		;80a3   ; ...desde la columna 0x19
	add a,040h		;80a5
	ld l,a			;80a7
L_80A8:
	push hl			;80a8   ; la VRAM, guardada
	call insignia_pinta		;80a9   ; sus dos filas de caracteres
	pop hl			;80ac   ; la VRAM
	ld a,l			;80ad   ; la columna...
	add a,b			;80ae   ; ...+ el ancho
	ld l,a			;80af
	ld b,008h		;80b0   ; 8 cuadros...
	push hl			;80b2
L_80B3:
	push bc			;80b3
	call cede		;80b4   ; ...de espera
	pop bc			;80b7
	djnz L_80B3		;80b8   ; los 8
	pop hl			;80ba
	jp L_8076		;80bb   ; la siguiente
insignia_pinta:		; Dos filas de B caracteres seguidos desde el de (DE + 1)
	call L_80C1		;80be   ; la fila de arriba (y sigue con la de abajo)
L_80C1:
	inc de			;80c1   ; el caracter
	ld a,(de)			;80c2   ; de la tabla
	push bc			;80c3   ; guardados
	push hl			;80c4
	call caracteres_seguidos		;80c5   ; B seguidos
	pop hl			;80c8
	ld bc,00020h		;80c9   ; la fila de abajo
	add hl,bc			;80cc
	pop bc			;80cd
	ret			;80ce   ; listo
caracteres_seguidos:		; B caracteres consecutivos desde el A en la VRAM HL
	ld c,a			;80cf   ; en C
L_80D0:
	call 0004dh		;80d0   ; BIOS WRTVRM - Writes data in VRAM | WRTVRM
	inc hl			;80d3   ; la siguiente posicion
	inc c			;80d4   ; el siguiente caracter
	ld a,c			;80d5
	djnz L_80D0		;80d6   ; los B
	ret			;80d8   ; listo
borra_naves:		; Borra las naves de reserva: 8 filas x 6 desde 0x1919
	ld hl,01919h		;80d9   ; las naves
	jr L_80E1		;80dc   ; sigue
borra_insignias:		; Borra las insignias: 8 filas x 6 desde 0x1A19
	ld hl,01a19h		;80de   ; las insignias
L_80E1:
	ld b,008h		;80e1   ; 8 filas
L_80E3:
	push bc			;80e3
	ld bc,00006h		;80e4   ; de 6...
	xor a			;80e7   ; ...a 0
	call 00056h		;80e8   ; BIOS FILVRM - Fills VRAM with value | FILVRM
	ld a,l			;80eb   ; la fila...
	add a,020h		;80ec   ; ...de abajo
	ld l,a			;80ee
	pop bc			;80ef
	djnz L_80E3		;80f0   ; las 8
	ret			;80f2   ; listo
nave_extra:		; Una nave mas (0xE00E, como mucho 255) y se pintan otra vez
	ld hl,0e00eh		;80f3   ; las naves
	inc (hl)			;80f6   ; una mas
	jr nz,naves_pinta		;80f7   ; sin pasar de 255
	dec (hl)			;80f9   ; se queda en 255
naves_pinta:		; Las naves de reserva a la derecha: hasta 6 dibujadas (2 x 2 caracteres 0x90-0x93); con 7 o mas, el numero y SHIP
	call borra_naves		;80fa   ; fuera las de antes
	ld de,0e00eh		;80fd   ; las naves
	ld a,(de)			;8100
	and a			;8101   ; ninguna:...
	ret z			;8102   ; ...nada
	cp 007h		;8103   ; 7 o mas?
	jr nc,L_8132		;8105   ; si: el numero
	ld hl,01939h		;8107   ; la primera, en 0x1939
	ld b,a			;810a   ; B naves
L_810B:
	push bc			;810b
	push hl			;810c
	ld a,090h		;810d   ; la fila de arriba: 0x90...
	ld b,002h		;810f   ; ...0x91
	call caracteres_seguidos		;8111   ; seguidos
	pop hl			;8114
	push hl			;8115
	ld de,00020h		;8116   ; la fila de abajo
	add hl,de			;8119
	ld a,092h		;811a   ; 0x92...
	ld b,002h		;811c   ; ...0x93
	call caracteres_seguidos		;811e   ; seguidos
	pop hl			;8121   ; la VRAM
	inc hl			;8122   ; dos columnas...
	inc hl			;8123   ; ...mas alla
	ld a,l			;8124   ; la columna...
	or 0e0h		;8125   ; ...ya la 31?
	inc a			;8127
	jr nz,L_812E		;8128   ; no
	ld de,0005ah		;812a   ; si: dos filas mas abajo
	add hl,de			;812d
L_812E:
	pop bc			;812e
	djnz L_810B		;812f   ; las B
	ret			;8131   ; listo
L_8132:
	ld hl,0197ch		;8132   ; en 0x197C
	ld bc,00101h		;8135   ; 1 byte, 1 cifra
	call escribe_bcd		;8138   ; el numero de naves
	ld hl,08189h		;813b   ; SHIP
	jp texto		;813e   ; a la pantalla
nave_nueva:		; Pone la nave en su sitio (y 0xA3, x 0x60, blanca) y gasta una de reserva
	ld hl,0e7b4h		;8141
	ld (hl),0a3h		;8144   ; y = 0xA3
	inc hl			;8146
	ld (hl),060h		;8147   ; x = 0x60
	inc hl			;8149
	ld (hl),000h		;814a   ; el dibujo 0
	inc hl			;814c
	ld (hl),00fh		;814d   ; blanco
	ld hl,0e00eh		;814f   ; las de reserva...
	dec (hl)			;8152   ; ...una menos
	jr naves_pinta		;8153   ; y se pintan

; ----------------------------------------------------------------------
; DATOS insignias_tabla: Las 6 insignias [valor][ancho][caracter de arriba][de
;   abajo]: 1, 5, 10, 20, 30 y 50
;   0x8155..0x816d  (24 bytes)
DATA_insignias_tabla:
	defb 001h,001h,0b4h,0b5h,005h,001h,0b6h,0b7h,00ah,002h,0b8h,0bah,014h,002h,0bch,0beh	; 8155  ................
	defb 01eh,002h,0c0h,0c2h,032h,002h,0c4h,0c6h	; 8165  ....2...

; ----------------------------------------------------------------------
; DATOS texto_stage: STAGE (en 0x1989)
;   0x816d..0x8175  (8 bytes)
DATA_texto_stage:
	defb 089h,019h,005h,083h,084h,071h,077h,075h	; 816d  .....qwu

; ----------------------------------------------------------------------
; DATOS texto_challenging: CHALLENGING STAGE (en 0x1985)
;   0x8175..0x8189  (20 bytes)
DATA_texto_challenging:
	defb 085h,019h,011h,073h,078h,071h,07ch,07ch,075h,07eh,077h,079h,07eh,077h,000h,083h	; 8175  ...sxq||u~wy~w..
	defb 084h,071h,077h,075h	; 8185

; ----------------------------------------------------------------------
; DATOS texto_ship: SHIP (en 0x195A), con 7 naves o mas
;   0x8189..0x8190  (7 bytes)
DATA_texto_ship:
	defb 05ah,019h,004h,013h,008h,009h,010h	; 8189

; ======================================================================
; CODIGO 0x8190..0x85c7  (1079 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== TAREA 8: LOS CHOQUES =====
; ----------------------------------------------------------------------
choques_cede:		; Cede el cuadro y vuelve a empezar
	call cede		;8190   ; un cuadro
choques:		; Tarea 8: el rayo atrapa la nave, los disparos contra los que vuelan y contra la formacion, y lo que choca con la nave
	ld de,0e028h		;8193   ; en la fase 0, con la nave en su sitio y el rayo abierto del todo (0xE120 = 2)...
	ld a,(de)			;8196   ; la fase
	and a			;8197
	jr nz,L_81BE		;8198   ; otra que la 0: no
	ld a,(0e7b4h)		;819a   ; la y de la nave
	cp 0a3h		;819d   ; en su sitio?
	jr nz,L_81BE		;819f   ; no
	ld hl,0e120h		;81a1
	ld a,(hl)			;81a4   ; el rayo
	cp 002h		;81a5   ; abierto del todo?
	jr nz,L_81BE		;81a7   ; no
	inc hl			;81a9   ; ...a menos de 30 pixeles de su x: atrapada (fase 2)
	ld a,(0e7b5h)		;81aa   ; la x de la nave...
	sub (hl)			;81ad   ; ...menos la del rayo
	jr nc,L_81B2		;81ae   ; positiva
	neg		;81b0   ; el valor absoluto
L_81B2:
	cp 01eh		;81b2   ; menos de 30?
	jr nc,L_81BE		;81b4   ; no
	ld a,002h		;81b6   ; la fase 2...
	ld (de),a			;81b8   ; ...atrapada
	ld a,001h		;81b9   ; 1...
	ld (0e018h),a		;81bb   ; ...en 0xE018
L_81BE:
	ld de,0e7b8h		;81be   ; el primer disparo (sprite 0xE7B8): si da, se libera
	call disparo_da		;81c1   ; ha dado?
	jr z,L_81CF		;81c4   ; no
	xor a			;81c6   ; el disparo libre...
	ld (0e130h),a		;81c7
	ld a,0e0h		;81ca   ; ...y su sprite fuera
	ld (0e7b8h),a		;81cc
L_81CF:
	ld de,0e7bch		;81cf   ; el segundo (0xE7BC)
	call disparo_da		;81d2   ; ha dado?
	jp z,choque_nave		;81d5   ; no: lo que choca con la nave
	xor a			;81d8   ; el disparo libre...
	ld (0e136h),a		;81d9
	ld a,0e0h		;81dc   ; ...y su sprite fuera
	ld (0e7bch),a		;81de
	jp choque_nave		;81e1   ; lo que choca con la nave
disparo_da:		; Un disparo contra los 12 sprites de los que vuelan (13 en las fases 5-7): a menos de 6 en y y de 7 en x (el de la nave doble, ancho: +2 y 15)
	ld a,(de)			;81e4   ; la y del disparo
	cp 0e0h		;81e5   ; fuera?...
	ret z			;81e7   ; ...nada (Z)
	ex af,af'			;81e8   ; a A'
	inc e			;81e9   ; la x
	ld a,(de)			;81ea
	dec e			;81eb
	exx			;81ec   ; (a los otros)
	ld e,a			;81ed   ; E = la x
	ex af,af'			;81ee
	ld d,a			;81ef   ; D = la y
	ld a,(0e028h)		;81f0   ; la fase
	dec a			;81f3   ; 1:...
	jr z,L_81FB		;81f4   ; ...la doble
	ld bc,00007h		;81f6   ; sin correr, 7 de ancho
	jr L_81FE		;81f9   ; sigue
L_81FB:
	ld bc,0020fh		;81fb   ; corrido 2, 15 de ancho
L_81FE:
	ld hl,0e780h		;81fe   ; los sprites de los que vuelan
	exx			;8201   ; (a los de antes)
	ld bc,00c00h		;8202   ; 12; C = los que da
	ld a,(0e028h)		;8205   ; la fase
	sub 005h		;8208   ; 5-7?
	cp 003h		;820a
	jr nc,L_820F		;820c   ; no
	inc b			;820e   ; si: 13
L_820F:
	exx			;820f   ; (a los otros)
	ld a,d			;8210   ; la y del disparo...
	sub (hl)			;8211   ; ...menos la del sprite
	jp p,L_8217		;8212   ; positiva
	neg		;8215   ; el valor absoluto
L_8217:
	cp 006h		;8217   ; la y
	jp nc,L_8246		;8219   ; no
	inc l			;821c   ; la x
	ld a,e			;821d   ; la x del disparo...
	add a,b			;821e   ; ...corrida...
	sub (hl)			;821f   ; ...menos la del sprite
	jp p,L_8225		;8220   ; positiva
	neg		;8223   ; el valor absoluto
L_8225:
	dec l			;8225   ; (el sprite)
	cp c			;8226   ; dentro del ancho?
	jp nc,L_8246		;8227   ; no
	ld a,l			;822a   ; el objeto de ese sprite
	exx			;822b   ; (a los de antes)
	inc c			;822c   ; uno mas tocado
	sub 080h		;822d   ; el sprite - 0x80...
	add a,a			;822f   ; ...x 4...
	add a,a			;8230
	add a,004h		;8231   ; ...+ 4:...
	ld l,a			;8233   ; ...su objeto, +4
	ld h,0e4h		;8234   ; en 0xE4xx
	ld a,(hl)			;8236   ; los que se estan posando, quietos o saliendo (estados 3-5) no se tocan
	and 07fh		;8237   ; el estado sin el espejo...
	ld (0e032h),a		;8239   ; ...en 0xE032
	sub 003h		;823c   ; 3-5?
	cp 003h		;823e
	exx			;8240   ; (a los otros)
	jr c,L_8246		;8241   ; si: no se toca
	call enemigo_tocado		;8243   ; tocado
L_8246:
	inc l			;8246   ; el sprite siguiente
	inc l			;8247
	inc l			;8248
	inc l			;8249
	exx			;824a   ; (a los de antes)
	dec b			;824b   ; los 12
	jp nz,L_820F		;824c
	jp disparo_formacion		;824f   ; y la formacion
enemigo_tocado:		; El disparo da a un objeto: segun su tipo, puntos, sonido y fuera (el jefe aguanta dos)
	exx			;8252   ; (HL = el objeto, +4)
	xor a			;8253   ; 0...
	ld (0e030h),a		;8254   ; ...en 0xE030
	ld a,l			;8257   ; +9 >= 45: sin casilla en la formacion (0xE030 = 1)
	add a,005h		;8258
	ld l,a			;825a
	ld a,(hl)			;825b   ; su casilla...
	ld (0e031h),a		;825c   ; ...en 0xE031
	cp 02dh		;825f   ; menos de 45?
	jr c,L_8268		;8261   ; si
	ld a,001h		;8263   ; si no, 0xE030 = 1
	ld (0e030h),a		;8265
L_8268:
	ld a,l			;8268   ; +9 - 9...
	sub 009h		;8269
	ld l,a			;826b   ; ...+0
	push de			;826c   ; guardados
	push hl			;826d
	ld a,(hl)			;826e   ; 1 = la nave capturada, 2 = jefe, 3 = mariposa, 4 = abeja
	dec a			;826f   ; 1?
	jp z,capturada_tocada		;8270   ; la nave capturada
	dec a			;8273   ; 2?
	jp z,jefe_tocado		;8274   ; el jefe
	dec a			;8277   ; 3?
	jp z,mariposa_tocada		;8278   ; una mariposa
	dec a			;827b   ; 4?
	jp z,abeja_tocada		;827c   ; una abeja
	ld a,006h		;827f   ; otro tipo (los de los desafios): 6 puntos; el ultimo de la oleada (0xE0A9 = 0) da el premio de 0xE0AA
	ld hl,0e0a9h		;8281   ; los que quedan de la oleada
	dec (hl)			;8284   ; menos uno
	jr nz,L_828A		;8285   ; quedan: 6
	ld a,(0e0aah)		;8287   ; el ultimo: el premio
L_828A:
	ld (0e033h),a		;828a   ; los puntos que tocan
	ld a,001h		;828d   ; el sonido...
	ld (0e1e0h),a		;828f   ; ...del golpe
	ld a,(0e030h)		;8292   ; sin casilla?
	and a			;8295
	jp nz,tocado_puntos		;8296   ; si: los puntos
	ld hl,0e010h		;8299   ; uno menos vivo, y uno menos de su fila
	dec (hl)			;829c   ; uno menos vivo
	ld a,(0e031h)		;829d   ; la casilla
	cp 019h		;82a0   ; menos de 25?
	jr nc,L_82AB		;82a2   ; no
	ld hl,0e012h		;82a4   ; una mariposa menos
	dec (hl)			;82a7   ; (de 0xE012)
	jp tocado_puntos		;82a8   ; y los puntos
L_82AB:
	ld hl,0e013h		;82ab   ; una abeja menos
	dec (hl)			;82ae   ; (de 0xE013)
	jp tocado_puntos		;82af   ; y los puntos
jefe_tocado:		; El jefe: el primer disparo lo pone azul (color 4), el segundo lo mata
	exx			;82b2   ; (el objeto)
	inc l			;82b3   ; +1...
	inc l			;82b4
	inc l			;82b5   ; ...+3
	ld a,(hl)			;82b6   ; el color
	cp 004h		;82b7   ; ya azul (4)?
	jr z,jefe_muerto		;82b9   ; si: muere
	ld a,001h		;82bb   ; el sonido...
	ld (0e1f8h),a		;82bd   ; ...del primer golpe
	ld (hl),004h		;82c0   ; azul
	dec l			;82c2   ; +0
	dec l			;82c3
	dec l			;82c4
	exx			;82c5   ; (a los de antes)
	pop hl			;82c6   ; recupera...
	pop de			;82c7
	exx			;82c8   ; (a los otros)
	ret			;82c9   ; listo
jefe_muerto:		; Jefe abatido: 120 cuadros sin balas (0xE01A); los puntos van segun la escolta que lleve (+12) o, en el desafio, el ultimo de la oleada da el premio
	ld a,001h		;82ca   ; el sonido...
	ld (0e1f0h),a		;82cc   ; ...del jefe que cae
	ld a,078h		;82cf   ; 120 cuadros...
	ld (0e01ah),a		;82d1   ; ...sin balas
	dec l			;82d4   ; +0
	dec l			;82d5
	dec l			;82d6
	exx			;82d7   ; (a los de antes)
	ld a,(0e00dh)		;82d8   ; 0xE00D
	cp 003h		;82db   ; 3: desafio?
	jr nz,L_82EC		;82dd   ; no
	ld hl,0e0a9h		;82df   ; los que quedan de la oleada
	dec (hl)			;82e2   ; menos uno
	jr nz,L_82EC		;82e3   ; quedan
	ld a,0ffh		;82e5   ; el ultimo:...
	ld (0e033h),a		;82e7   ; ...0xFF: el premio
	jr L_82F8		;82ea   ; sigue
L_82EC:
	push hl			;82ec   ; (HL...
	pop hl			;82ed   ; ...el objeto)
	ld a,l			;82ee
	add a,00ch		;82ef   ; +12:...
	ld l,a			;82f1
	ld a,(hl)			;82f2   ; ...los de escolta...
	add a,003h		;82f3   ; ...+ 3...
	ld (0e033h),a		;82f5   ; ...los puntos
L_82F8:
	pop hl			;82f8   ; el objeto
	push hl			;82f9   ; guardado
	ld a,(0e032h)		;82fa   ; si estaba echando el rayo (estado 9), el rayo se recoge
	cp 009h		;82fd   ; estado 9?
	jr nz,L_834F		;82ff   ; no
	ld a,003h		;8301   ; si: el rayo...
	ld (0e120h),a		;8303   ; ...se recoge
	jr L_834F		;8306   ; sigue
capturada_tocada:		; La nave capturada derribada: se pierde; vuelve la fase 0
	xor a			;8308   ; 0...
	ld (0e0a5h),a		;8309   ; ...0xE0A5 = 0
	inc a			;830c   ; 1:...
	ld (0e1d0h),a		;830d   ; ...los sonidos...
	ld (0e218h),a		;8310   ; ...de la nave...
	ld (0e220h),a		;8313   ; ...que cae
	ld hl,0e028h		;8316   ; la fase...
	ld a,(hl)			;8319
	ld (hl),000h		;831a   ; ...a 0
	cp 005h		;831c   ; era la 5?
	jr nz,L_8324		;831e   ; no
	ld hl,0e4d7h		;8320   ; si: uno mas volando
	inc (hl)			;8323
L_8324:
	ld hl,0e7b0h		;8324   ; la segunda nave
	ld a,(hl)			;8327   ; su y
	inc a			;8328   ; 0xFF?
	jr nz,L_832F		;8329   ; no
	inc l			;832b   ; su dibujo
	inc l			;832c
	ld a,(hl)			;832d
	and a			;832e   ; (0?)
L_832F:
	ld a,009h		;832f   ; premio 9...
	jr nz,L_8334		;8331   ; ...si no
	dec a			;8333   ; ...o 8
L_8334:
	ld (0e033h),a		;8334   ; los puntos que tocan
	jr tocado_puntos		;8337   ; y los puntos
mariposa_tocada:		; Mariposa
	inc a			;8339   ; el sonido...
	ld (0e1e8h),a		;833a   ; ...de la mariposa
	pop hl			;833d   ; el objeto
	push hl			;833e
	ld a,006h		;833f   ; premio 6
	ld (0e033h),a		;8341   ; los puntos que tocan
	jr L_834F		;8344   ; sigue
abeja_tocada:		; Abeja
	inc a			;8346   ; el sonido...
	ld (0e1e0h),a		;8347   ; ...de la abeja
	ld a,007h		;834a   ; premio 7
	ld (0e033h),a		;834c   ; los puntos que tocan
L_834F:
	ld a,(0e030h)		;834f   ; uno menos de su tipo (0xE00F + tipo) y de los vivos
	and a			;8352   ; sin casilla?
	jr nz,tocado_puntos		;8353   ; si: solo los puntos
	ld a,(hl)			;8355   ; el tipo...
	ld hl,0e00fh		;8356   ; ...+ 0xE00F
	add a,l			;8359
	ld l,a			;835a
	jr nc,L_835E		;835b
	inc h			;835d
L_835E:
	dec (hl)			;835e   ; uno menos de su tipo
	ld hl,0e010h		;835f
	dec (hl)			;8362   ; uno menos vivo
tocado_puntos:		; Un acierto mas (0xE0A0), los puntos de la tabla (0x8598) y la explosion en el anillo de 0xE100
	ld hl,0e0a0h		;8363
	inc (hl)			;8366   ; un acierto mas
	ld hl,0e033h		;8367
	ld a,(hl)			;836a   ; los puntos que tocan
	cp 0ffh		;836b   ; 0xFF?
	jr nz,L_8378		;836d   ; no
	ld a,(0e0aah)		;836f   ; el premio del desafio...
	ld (hl),a			;8372   ; ...apuntado
	call suma_puntos		;8373   ; se suma
	ld a,003h		;8376   ; y ademas el 3
L_8378:
	call suma_puntos		;8378   ; se suman
	pop hl			;837b   ; el objeto
	pop de			;837c
	ld (hl),000h		;837d   ; libre
	exx			;837f   ; (a los otros)
	push de			;8380   ; uno menos volando
	ld de,0e4d7h		;8381   ; los que vuelan...
	ld a,(de)			;8384
	dec a			;8385   ; ...menos uno
	ld (de),a			;8386
	ld a,(0e110h)		;8387   ; el anillo de 4 explosiones de 0xE100: [0xFF][puntos][y][x]
	ld e,a			;838a   ; en E
	add a,004h		;838b   ; + 4...
	and 00fh		;838d   ; ...de 0 a 12
	ld (0e110h),a		;838f   ; apuntada
	ld a,e			;8392   ; la de ahora
	ld de,0e100h		;8393   ; en 0xE100
	add a,e			;8396
	ld e,a			;8397
	ld a,0ffh		;8398   ; 0xFF: en marcha
	ld (de),a			;839a
	inc e			;839b   ; +1
	ld a,(0e033h)		;839c   ; los puntos
	ld (de),a			;839f
	inc e			;83a0   ; +2
	ld a,(hl)			;83a1   ; la y del sprite
	ld (de),a			;83a2
	inc l			;83a3   ; la x...
	inc e			;83a4   ; +3
	ld a,(hl)			;83a5
	ld (de),a			;83a6   ; ...la x
	dec l			;83a7   ; el sprite
	pop de			;83a8   ; el sprite del enemigo fuera
	ld (hl),0e0h		;83a9
	ret			;83ab   ; listo
disparo_formacion:		; El disparo contra la formacion pintada con caracteres: primero los 4 jefes (y = 0x0F, a menos de 6)
	exx			;83ac   ; (D = la y, E = la x)
	ld hl,0e300h		;83ad   ; las casillas
	ld a,d			;83b0   ; la y del disparo...
	sub 00fh		;83b1   ; ...menos la de los jefes
	jp p,L_83B8		;83b3   ; positiva
	neg		;83b6   ; el valor absoluto
L_83B8:
	cp 006h		;83b8   ; menos de 6?
	jr nc,disparo_filas		;83ba   ; no: las filas
	exx			;83bc
	ld b,004h		;83bd   ; 4 jefes
L_83BF:
	exx			;83bf
	ld a,(hl)			;83c0   ; las 4 casillas de los jefes: 1 = entero, 2 = tocado
	and a			;83c1   ; alguien?
	jp z,L_8428		;83c2   ; no: el siguiente
	push hl			;83c5   ; la x de la casilla (0xE32D + casilla), a menos de C
	ld a,l			;83c6   ; + 45:...
	add a,02dh		;83c7
	ld l,a			;83c9   ; ...la x de la casilla
	ld a,e			;83ca   ; la x del disparo...
	add a,b			;83cb   ; ...corrida...
	sub (hl)			;83cc   ; ...menos la de la casilla
	jp p,L_83D2		;83cd   ; positiva
	neg		;83d0   ; el valor absoluto
L_83D2:
	cp c			;83d2   ; dentro del ancho?
	jr nc,L_8427		;83d3   ; no
	ld a,l			;83d5   ; - 45:...
	sub 02dh		;83d6   ; ...la casilla otra vez
	ld l,a			;83d8
	ld a,(hl)			;83d9   ; entero: se queda tocado (0x841D)
	dec a			;83da   ; 1: entero?
	jr z,jefe_formacion_tocado		;83db   ; si: queda tocado
	ld (0e1f0h),a		;83dd   ; tocado: abatido, uno menos vivo, de los jefes y de los que pueden atacar
	push hl			;83e0   ; la casilla, guardada
	ld hl,0e010h		;83e1   ; uno menos vivo
	dec (hl)			;83e4
	ld hl,0e011h		;83e5   ; un jefe menos
	dec (hl)			;83e8
	ld hl,0e014h		;83e9   ; uno menos que puede bajar
	dec (hl)			;83ec
	push de			;83ed   ; guardados
	push bc			;83ee
	xor a			;83ef   ; 150 puntos (indice 0)
	call suma_puntos		;83f0   ; los 150 puntos
	pop bc			;83f3   ; recupera
	pop de			;83f4
	pop hl			;83f5
	ld (hl),000h		;83f6   ; la casilla vacia y la explosion en el anillo de 0xE100, a la y de los jefes (0x0F) y la x de la casilla
	ld a,l			;83f8   ; + 45:...
	add a,02dh		;83f9
	ld l,a			;83fb   ; ...la x de la casilla
	push de			;83fc
	ld a,(0e110h)		;83fd   ; la siguiente del anillo
	ld e,a			;8400   ; en E
	add a,004h		;8401   ; + 4...
	and 00fh		;8403   ; ...de 0 a 12
	ld (0e110h),a		;8405   ; apuntada
	ld a,e			;8408   ; la de ahora
	ld de,0e100h		;8409   ; en 0xE100
	add a,e			;840c
	ld e,a			;840d
	ld a,0ffh		;840e   ; 0xFF: en marcha
	ld (de),a			;8410
	inc e			;8411   ; +1
	inc e			;8412   ; +2
	inc e			;8413   ; +3
	ld a,(hl)			;8414   ; la x
	ld (de),a			;8415   ; en +3
	dec e			;8416   ; +2
	ld a,00fh		;8417   ; la y de los jefes...
	ld (de),a			;8419   ; ...en +2
	pop de			;841a   ; recupera
	jr L_8424		;841b   ; sigue
jefe_formacion_tocado:		; El primer disparo al jefe en la formacion: casilla = 2 (azul) y su sonido
	ld (hl),002h		;841d   ; azul
	ld a,001h		;841f   ; el sonido...
	ld (0e1f8h),a		;8421   ; ...del primer golpe
L_8424:
	exx			;8424
	inc c			;8425   ; uno mas tocado
	exx			;8426
L_8427:
	pop hl			;8427   ; la casilla
L_8428:
	inc l			;8428   ; la siguiente
	exx			;8429
	djnz L_83BF		;842a   ; los 4
	exx			;842c   ; (a los otros)
disparo_filas:		; Las 4 filas de 10 de debajo: la y de cada fila (0xE35F...) a menos de 6, y despues cada casilla por su x
	ld hl,0e35fh		;842d   ; la y de la primera fila
	ld a,004h		;8430   ; 4 filas...
L_8432:
	ex af,af'			;8432   ; ...en A'
	ld a,d			;8433   ; la y del disparo...
	sub (hl)			;8434   ; ...menos la de la fila
	jp p,L_843A		;8435   ; positiva
	neg		;8438   ; el valor absoluto
L_843A:
	cp 006h		;843a   ; menos de 6?
	jp nc,L_84B6		;843c   ; no: la fila siguiente
	push hl			;843f   ; la y, guardada
	ld a,l			;8440   ; - 0x5A:...
	sub 05ah		;8441   ; ...la primera casilla de la fila
	ld l,a			;8443
	exx			;8444
	ld b,00ah		;8445   ; 10 casillas
L_8447:
	exx			;8447
	ld a,(hl)			;8448   ; alguien?
	and a			;8449   ; no...
	jr z,L_84B0		;844a   ; ...la siguiente
	push hl			;844c   ; la casilla, guardada
	ld a,l			;844d   ; + 45:...
	add a,02dh		;844e
	ld l,a			;8450   ; ...la x
	ld a,e			;8451   ; la x del disparo...
	add a,b			;8452   ; ...corrida...
	sub (hl)			;8453   ; ...menos la de la casilla
	jp p,L_8459		;8454   ; positiva
	neg		;8457   ; el valor absoluto
L_8459:
	cp c			;8459   ; dentro del ancho?
	jr nc,L_84AF		;845a   ; no
	push de			;845c   ; guardados
	push hl			;845d
	ex af,af'			;845e   ; la fila...
	ld d,a			;845f   ; ...en D
	ex af,af'			;8460
	ld a,d			;8461   ; las dos filas de arriba son mariposas: 80 puntos, 0xE012 y 0xE015 menos uno; las dos de abajo, abejas: 50 puntos, 0xE013 y 0xE016
	ld de,0e012h		;8462   ; las mariposas de la fila
	ld hl,0e015h		;8465   ; las mariposas que bajan
	cp 003h		;8468   ; la fila 3 o 4?
	jr nc,L_8477		;846a   ; si
	inc de			;846c   ; no: las abejas...
	inc hl			;846d   ; ...de una y otra
	ld a,001h		;846e   ; el sonido...
	ld (0e1e0h),a		;8470   ; ...de la abeja
	ld a,002h		;8473   ; 50 puntos
	jr L_847C		;8475   ; sigue
L_8477:
	ld a,001h		;8477   ; el sonido...
	ld (0e1e8h),a		;8479   ; ...de la mariposa
L_847C:
	dec (hl)			;847c   ; una menos que puede bajar
	ex de,hl			;847d
	dec (hl)			;847e   ; una menos en la fila
	push bc			;847f
	call suma_puntos		;8480   ; los puntos
	pop bc			;8483
	ld hl,0e010h		;8484   ; uno menos...
	dec (hl)			;8487   ; ...vivo
	ld hl,0e110h		;8488   ; la explosion en el anillo, con la y de la fila y la x de la casilla
	ld a,(hl)			;848b   ; la siguiente del anillo
	ld e,(hl)			;848c   ; en E
	add a,004h		;848d   ; + 4...
	and 00fh		;848f   ; ...de 0 a 12
	ld (hl),a			;8491   ; apuntada
	ld d,0e1h		;8492   ; en 0xE1xx
	pop hl			;8494   ; la casilla
	ld a,0ffh		;8495   ; 0xFF: en marcha
	ld (de),a			;8497
	inc e			;8498   ; +1
	xor a			;8499   ; 0...
	ld (de),a			;849a   ; ...sin puntos escritos
	inc e			;849b   ; +2
	inc e			;849c   ; +3
	ld a,(hl)			;849d   ; la x...
	ld (de),a			;849e   ; ...en +3
	dec e			;849f   ; +2
	ld a,l			;84a0   ; + 45...
	add a,02dh		;84a1
	ld l,a			;84a3
	ld a,(hl)			;84a4   ; ...la y...
	ld (de),a			;84a5   ; ...en +2
	pop de			;84a6
	pop hl			;84a7   ; la casilla
	ld (hl),000h		;84a8   ; vacia
	exx			;84aa
	inc c			;84ab   ; uno mas tocado
	exx			;84ac
	jr L_84B0		;84ad   ; sigue
L_84AF:
	pop hl			;84af   ; la casilla
L_84B0:
	inc l			;84b0   ; la siguiente
	exx			;84b1
	djnz L_8447		;84b2   ; las 10
	exx			;84b4   ; (a los otros)
	pop hl			;84b5   ; la y de la fila
L_84B6:
	ld a,l			;84b6
	add a,00ah		;84b7   ; la fila siguiente:...
	ld l,a			;84b9   ; ...10 mas alla
	ex af,af'			;84ba   ; las que quedan...
	dec a			;84bb   ; ...menos una
	jp nz,L_8432		;84bc   ; las 4
disparo_fin:		; Z = el disparo no ha dado a nadie (C = cuantos ha tocado)
	exx			;84bf
	ld a,c			;84c0   ; cuantos ha tocado
	and a			;84c1   ; (Z: ninguno)
	ret			;84c2   ; listo
choque_nave:		; Lo que choca con la nave: en las fases 0 y 4 o mas, la nave; en la 1, las dos; en la 2 y la 3, nada
	ld a,(0e028h)		;84c3   ; la fase
	dec a			;84c6   ; 0?...
	jp m,L_84D9		;84c7   ; ...la nave
	jr z,L_84D3		;84ca   ; 1: las dos
	cp 003h		;84cc   ; 4 o mas?...
	jr nc,L_84D9		;84ce   ; ...la nave
	jp choques_cede		;84d0   ; 2 y 3: nada
L_84D3:
	ld hl,0e7b0h		;84d3   ; la segunda nave
	call nave_choca		;84d6   ; choca?
L_84D9:
	ld hl,0e7b4h		;84d9   ; la nave
	call nave_choca		;84dc   ; choca?
	jp choques_cede		;84df   ; y el siguiente cuadro
nave_choca:		; Una nave (en y = 0xA3) contra los 12 o 13 que vuelan (|dy| + |dx| < 14) y contra las 8 balas (< 8)
	ld d,(hl)			;84e2   ; la y de la nave
	ld a,d			;84e3
	cp 0a3h		;84e4   ; en su sitio?
	ret nz			;84e6   ; no: nada
	push hl			;84e7   ; la nave, guardada
	inc l			;84e8
	ld e,(hl)			;84e9   ; la x
	ld hl,0e780h		;84ea   ; los sprites de los que vuelan
	ld b,00ch		;84ed   ; 12
	ld a,(0e028h)		;84ef   ; la fase
	sub 005h		;84f2   ; 5-7?
	cp 003h		;84f4
	jr nc,L_84F9		;84f6   ; no
	inc b			;84f8   ; si: 13
L_84F9:
	ld a,d			;84f9   ; la y de la nave...
	sub (hl)			;84fa   ; ...menos la del sprite
	jr nc,L_84FF		;84fb   ; positiva
	neg		;84fd   ; el valor absoluto
L_84FF:
	ld c,a			;84ff   ; en C
	ld a,e			;8500   ; la x de la nave...
	inc l			;8501   ; (+1)
	sub (hl)			;8502   ; ...menos la del sprite
	jr nc,L_8507		;8503   ; positiva
	neg		;8505   ; el valor absoluto
L_8507:
	add a,c			;8507   ; + la de la y
	jr c,L_850E		;8508   ; pasa de 255: lejos
	cp 00eh		;850a   ; menos de 14?...
	jr c,nave_contra_enemigo		;850c   ; ...choca
L_850E:
	inc l			;850e   ; el sprite siguiente
	inc l			;850f
	inc l			;8510
	djnz L_84F9		;8511   ; los 12
	ld hl,0e7c0h		;8513   ; los sprites de las balas
	ld b,008h		;8516   ; 8
L_8518:
	ld a,d			;8518   ; la y de la nave...
	sub (hl)			;8519   ; ...menos la de la bala
	jr nc,L_851E		;851a   ; positiva
	neg		;851c   ; el valor absoluto
L_851E:
	ld c,a			;851e   ; en C
	ld a,e			;851f   ; la x de la nave...
	inc l			;8520   ; (+1)
	sub (hl)			;8521   ; ...menos la de la bala
	jr nc,L_8526		;8522   ; positiva
	neg		;8524   ; el valor absoluto
L_8526:
	add a,c			;8526   ; + la de la y
	jr c,L_852D		;8527   ; pasa de 255: lejos
	cp 008h		;8529   ; menos de 8?...
	jr c,nave_contra_bala		;852b   ; ...choca
L_852D:
	inc l			;852d   ; la siguiente
	inc l			;852e
	inc l			;852f
	djnz L_8518		;8530   ; las 8
	pop hl			;8532   ; la nave
	ret			;8533   ; listo
nave_contra_enemigo:		; Choca con un enemigo: el enemigo cae tambien, con sus puntos
	xor a			;8534   ; 0...
	ld (0e032h),a		;8535   ; ...en 0xE032
	inc l			;8538   ; +3:...
	inc l			;8539
	ld (hl),004h		;853a   ; ...el color 4
	dec l			;853c   ; +0
	dec l			;853d
	dec l			;853e
	ld a,l			;853f   ; el sprite
	exx			;8540   ; (a los otros)
	sub 080h		;8541   ; - 0x80...
	add a,a			;8543   ; ...x 4...
	add a,a			;8544
	add a,004h		;8545   ; ...+ 4:...
	ld l,a			;8547   ; ...su objeto, +4
	ld h,0e4h		;8548   ; en 0xE4xx
	exx			;854a   ; (a los de antes)
	call enemigo_tocado		;854b   ; el enemigo cae
	jr nave_perdida		;854e   ; y la nave tambien
nave_contra_bala:		; Una bala: la bala se va
	dec l			;8550   ; la y de la bala
	ld (hl),0e0h		;8551   ; fuera
	ld de,0f980h		;8553   ; - 0x680:...
	add hl,de			;8556   ; ...la bala en 0xE140
	ld (hl),000h		;8557   ; libre
	ld hl,0e092h		;8559   ; las balas...
	dec (hl)			;855c   ; ...una menos
nave_perdida:		; La nave cae: si era la doble, queda una (la otra toma su x); si era la unica, 0xE017 y 0xE018 = 1 (fin de la vida); la explosion de la nave en 0xE116
	pop hl			;855d   ; la nave
	ld (hl),0e0h		;855e   ; fuera
	ld de,0e028h		;8560   ; la fase
	ld a,(de)			;8563
	dec a			;8564   ; 1: la doble?
	jr nz,L_857D		;8565   ; no
	ld (de),a			;8567   ; la fase 0
	ld a,l			;8568   ; la que cae...
	cp 0b0h		;8569   ; ...es la segunda?
	jp z,L_8585		;856b   ; si
	ld (hl),0a3h		;856e   ; la nave, otra vez en su sitio...
	inc l			;8570   ; +1
	ld c,(hl)			;8571   ; la x de la que cae
	ld de,0e7b0h		;8572   ; la segunda...
	ld a,0e0h		;8575   ; ...fuera
	ld (de),a			;8577
	inc e			;8578   ; su x...
	ld a,(de)			;8579
	ld (hl),a			;857a   ; ...a la nave
	jr L_8587		;857b   ; sigue
L_857D:
	ld a,001h		;857d   ; 1:...
	ld (0e017h),a		;857f   ; ...sin nave...
	ld (0e018h),a		;8582   ; ...y reapareciendo
L_8585:
	inc l			;8585   ; +1
	ld c,(hl)			;8586   ; la x
L_8587:
	ld hl,0e116h		;8587   ; la explosion de la nave
	ld a,(hl)			;858a   ; ya hay una?
	and a			;858b
	jr z,L_8593		;858c   ; no
	push hl			;858e
	call explosion_borra		;858f   ; se borra
	pop hl			;8592
L_8593:
	ld (hl),0ffh		;8593   ; en marcha
	inc hl			;8595   ; +1
	ld (hl),c			;8596   ; la x
	ret			;8597   ; listo
suma_puntos:		; Suma los puntos del indice A de la tabla 0x85C7
	add a,a			;8598   ; x 2
	ld hl,085c7h		;8599   ; la tabla de puntos
	add a,l			;859c
	ld l,a			;859d
	jr nc,L_85A1		;859e
	inc h			;85a0
L_85A1:
	ld d,(hl)			;85a1   ; el byte alto...
	inc hl			;85a2
	ld e,(hl)			;85a3   ; ...y el bajo
suma_bcd:		; Suma DE (BCD) a los puntos de 0xE040-0xE043 y avisa de que han cambiado (0xE044); con 0xE00B = 1 no suma
	ld a,(0e00bh)		;85a4   ; 0xE00B
	dec a			;85a7   ; 1:...
	ret z			;85a8   ; ...no suma
	ld a,001h		;85a9   ; los puntos...
	ld (0e044h),a		;85ab   ; ...han cambiado
	ld hl,0e043h		;85ae   ; las dos ultimas cifras
	ld a,(hl)			;85b1
	add a,e			;85b2   ; + el byte bajo...
	daa			;85b3   ; ...en BCD
	ld (hl),a			;85b4
	dec hl			;85b5   ; las dos siguientes
	ld a,(hl)			;85b6
	adc a,d			;85b7   ; + el alto...
	daa			;85b8   ; ...en BCD
	ld (hl),a			;85b9
	dec hl			;85ba   ; las siguientes
	ld a,(hl)			;85bb
	adc a,000h		;85bc   ; + el acarreo...
	daa			;85be   ; ...en BCD
	ld (hl),a			;85bf
	dec hl			;85c0   ; las primeras
	ld a,(hl)			;85c1
	adc a,000h		;85c2   ; + el acarreo...
	daa			;85c4   ; ...en BCD
	ld (hl),a			;85c5
	ret			;85c6   ; listo

; ----------------------------------------------------------------------
; DATOS puntos: 15 premios en BCD, lo que se suma a 0xE040-0xE043: jefe 150,
;   mariposa 80, abeja 50 en la formacion; jefe bajando 400, 800 o 1600 (sin
;   escolta, una o dos); 160, 100; nave capturada 500 o 1000; 160; premios del
;   desafio 1000, 1500, 2000, 3000
;   0x85c7..0x85e5  (30 bytes)
DATA_puntos:
	defb 001h,050h,000h,080h,000h,050h,004h,000h,008h,000h,016h,000h,001h,060h,001h,000h	; 85c7  .P...P.......`..
	defb 005h,000h,010h,000h,001h,060h,010h,000h,015h,000h,020h,000h,030h,000h	; 85d7  .....`.... .0.

; ======================================================================
; CODIGO 0x85e5..0x8675  (144 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== EL MARCADOR Y LAS NAVES EXTRA =====
; ----------------------------------------------------------------------
marcador:		; Si los puntos han cambiado (0xE044): el record, los dos marcadores y la nave extra
	ld a,(0e044h)		;85e5
	dec a			;85e8   ; cambiados?
	ret nz			;85e9   ; no: nada
	ld (0e044h),a		;85ea   ; ya no
	call record		;85ed   ; el record
	call record_pinta		;85f0   ; pintado
	call puntos_pinta		;85f3   ; los puntos pintados
	ld a,(0e045h)		;85f6   ; 0xE045 = las naves extra dadas; 0xE046 el tope (0xFF)
	ld hl,0e046h		;85f9   ; el tope
	cp (hl)			;85fc   ; llegado?
	ret z			;85fd   ; si: nada
	ld a,(0e041h)		;85fe   ; la extra cae cuando las decenas de millar (0xE041) son justo las de 0xE047: 30.000 la primera
	ld hl,0e047h		;8601   ; las de la siguiente extra
	cp (hl)			;8604   ; justo esas?
	ret nz			;8605   ; no: nada
	ld a,(0e045h)		;8606   ; la primera vez 0xE047 pasa a 0, y se le suma 0xE048 (7) en BCD: 70.000, 140.000, 210.000...
	and a			;8609   ; la primera?
	jr nz,L_860D		;860a   ; no
	ld (hl),a			;860c   ; si: 0xE047 = 0
L_860D:
	inc a			;860d   ; una mas dada
	cp 0ffh		;860e   ; sin pasar de 0xFF
	jr z,L_8615		;8610
	ld (0e045h),a		;8612   ; las dadas
L_8615:
	ld a,(0e048h)		;8615   ; + 7...
	add a,(hl)			;8618   ; ...a las de la siguiente...
	daa			;8619   ; ...en BCD
	ld (hl),a			;861a
	ld a,001h		;861b   ; su sonido y la nave
	ld (0e1a8h),a		;861d   ; el sonido...
	ld (0e1b0h),a		;8620   ; ...de la nave...
	ld (0e210h),a		;8623   ; ...extra
	jp nave_extra		;8626   ; y la nave
parpadeo_score:		; En partida, el letrero SCORE (0x462A) se pone y se quita cada 16 cuadros
	ld a,(0e009h)		;8629   ; el cuadro
	ld b,a			;862c   ; en B
	and 00fh		;862d   ; cada 16...
	ret nz			;862f   ; ...si no, nada
	ld hl,0462ah		;8630   ; SCORE
	bit 4,b		;8633   ; bit 4:...
	jp nz,texto		;8635   ; ...se pone
	jp texto_borra		;8638   ; ...o se quita
record_pinta:		; El record (0xE001) en 0x1859
	ld hl,01859h		;863b   ; en 0x1859
L_863E:
	ld de,0e001h		;863e   ; el record
	jr bcd_pinta		;8641   ; sigue
puntos_pinta:		; Los puntos (0xE040) en 0x18B9
	ld hl,018b9h		;8643   ; en 0x18B9
L_8646:
	ld de,0e040h		;8646   ; los puntos
bcd_pinta:		; 6 cifras de los 3 bytes de DE + 1; el byte de los millones no se escribe en cifras: de 1 a 6, otras tantas marcas (caracter 0x3A) en la fila de debajo
	ld bc,00304h		;8649   ; 3 bytes, 4 ceros delante en blanco
	push de			;864c   ; guardado
	inc de			;864d   ; desde el segundo byte
	call cifras		;864e   ; las cifras
	pop de			;8651   ; el primer byte...
	ld a,(de)			;8652   ; ...los millones
	and a			;8653   ; ninguno:...
	ret z			;8654   ; ...listo
	cp 007h		;8655   ; 7 o mas?
	jr nc,L_8667		;8657   ; si: GREAT
	ld b,a			;8659   ; B marcas
	ld de,0001fh		;865a   ; la fila de abajo,...
	add hl,de			;865d   ; ...una columna antes
L_865E:
	ld a,03ah		;865e   ; la marca
	call 0004dh		;8660   ; BIOS WRTVRM - Writes data in VRAM | WRTVRM
	dec hl			;8663   ; hacia la izquierda
	djnz L_865E		;8664   ; las B
	ret			;8666   ; listo
L_8667:
	ld de,0181ah		;8667   ; 7 millones o mas: los 6 bytes de 0x8675 a la VRAM HL + 0x181A; FALLO: HL ya es 0x185F o 0x18BF y GREAT cae en la tabla de colores (0x3079, 0x30D9), nunca en pantalla
	add hl,de			;866a   ; ...+ 0x181A
	ex de,hl			;866b   ; en DE
	ld hl,08675h		;866c   ; GREAT
	ld bc,00006h		;866f   ; 6 bytes
	jp 0005ch		;8672   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM

; ----------------------------------------------------------------------
; DATOS texto_great: " GREAT", en ASCII: con el fallo de 0x8667 se escribe
;   como colores y no se ve nunca
;   0x8675..0x867b  (6 bytes)
DATA_texto_great:
	defb 020h,047h,052h,045h,041h,054h	; 8675

; ======================================================================
; CODIGO 0x867b..0x872a  (175 bytes)
; ======================================================================


record:		; Si los puntos (0xE040-0xE043) pasan al record (0xE001-0xE004), se copian
	ld de,0e040h		;867b   ; los puntos
	ld hl,0e001h		;867e   ; el record
	ld b,004h		;8681   ; 4 bytes
L_8683:
	ld a,(de)			;8683   ; el byte de los puntos
	cp (hl)			;8684   ; menos que el del record?
	ret c			;8685   ; si: nada
	jr nz,L_868D		;8686   ; mas: se copia
	inc e			;8688   ; igual: el siguiente
	inc l			;8689
	djnz L_8683		;868a   ; los 4
	ret			;868c   ; iguales: listo
L_868D:
	ld a,(de)			;868d   ; el byte...
	ld (hl),a			;868e   ; ...al record
	inc e			;868f   ; el siguiente
	inc l			;8690
	djnz L_868D		;8691   ; los que quedan
	ret			;8693   ; listo

; ----------------------------------------------------------------------
; ===== TAREA 4: EXPLOSIONES, PUNTOS Y EL RAYO =====
; ----------------------------------------------------------------------
explosiones:		; Tarea 4, cada cuadro sin rayo: la explosion de la nave (0xE116) y despues las de los enemigos (0x875A)
	call cede		;8694   ; un cuadro
	ld hl,0e116h		;8697   ; la explosion de la nave
	ld a,(hl)			;869a   ; en marcha?
	and a			;869b
	jp z,explosiones_enemigos		;869c   ; no: las de los enemigos
	inc a			;869f   ; 0xFF: empieza: 0x18 cuadros (de 2 en 2)
	jr nz,L_86C9		;86a0   ; no es 0xFF: sigue
	ld (hl),018h		;86a2   ; 24 cuadros
	inc hl			;86a4   ; la columna: (x + 4) / 8 - 1, como mucho 0x15, en la fila de 0x1A60
	ld a,(hl)			;86a5   ; la x...
	add a,004h		;86a6   ; ...+ 4...
	srl a		;86a8   ; .../ 8...
	srl a		;86aa
	srl a		;86ac
	dec a			;86ae   ; ...- 1
	cp 016h		;86af   ; menos de 0x16?
	jr c,L_86B5		;86b1   ; si
	ld a,015h		;86b3   ; si no, 0x15
L_86B5:
	add a,060h		;86b5   ; + 0x60:...
	ld (hl),a			;86b7   ; ...la VRAM 0x1Axx
	ld a,001h		;86b8   ; el sonido de la explosion
	ld (0e198h),a		;86ba   ; los tres...
	ld (0e1a0h),a		;86bd   ; ...sonidos...
	ld (0e1c8h),a		;86c0   ; ...de la explosion
	ld hl,0872ah		;86c3   ; el primer dibujo
	jp explosion_pinta		;86c6   ; pintado
L_86C9:
	dec a			;86c9   ; a 0x10 y a 8, los otros dibujos; a 0, se repone el fondo
	dec a			;86ca
	ld (hl),a			;86cb   ; la cuenta
	jr z,L_8704		;86cc   ; acabada: el fondo
	cp 010h		;86ce   ; a 0x10?
	jr z,L_86D9		;86d0   ; el segundo dibujo
	cp 008h		;86d2   ; a 8?
	jr z,L_86DE		;86d4   ; el tercero
	jp explosiones_enemigos		;86d6   ; si no, nada
L_86D9:
	ld hl,0873ah		;86d9   ; el segundo
	jr explosion_pinta		;86dc   ; pintado
L_86DE:
	ld hl,0874ah		;86de   ; el tercero
	jr explosion_pinta		;86e1   ; pintado
explosion_pinta:		; 4 x 4 caracteres de la tabla HL en la VRAM 0x1Axx
	ld a,(0e117h)		;86e3   ; la columna
	ld e,a			;86e6   ; en E
	ld d,01ah		;86e7   ; la VRAM 0x1Axx
	ld b,004h		;86e9   ; 4 filas
L_86EB:
	push bc			;86eb   ; guardados
	push hl			;86ec
	push de			;86ed
	ld bc,00004h		;86ee   ; de 4
	call 0005ch		;86f1   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM
	pop hl			;86f4   ; la VRAM...
	ld bc,00020h		;86f5   ; ...una fila mas abajo
	add hl,bc			;86f8
	ex de,hl			;86f9   ; en DE
	pop hl			;86fa   ; el dibujo...
	ld c,004h		;86fb   ; ...4 mas alla
	add hl,bc			;86fd
	pop bc			;86fe
	djnz L_86EB		;86ff   ; las 4
	jp explosiones_enemigos		;8701   ; y las de los enemigos
L_8704:
	call explosion_borra		;8704   ; el fondo repuesto
	jp explosiones_enemigos		;8707   ; y las de los enemigos
explosion_borra:		; Repone 4 x 4 nombres desde la copia de la pantalla de 0xEF00
	ld a,(0e117h)		;870a   ; la columna
	ld e,a			;870d   ; en E
	ld d,01ah		;870e   ; la VRAM 0x1Axx
	ld l,e			;8710   ; la copia...
	ld h,0efh		;8711   ; ...en 0xEFxx
	ld b,004h		;8713   ; 4 filas
L_8715:
	push bc			;8715   ; guardados
	push hl			;8716
	push de			;8717
	ld bc,00004h		;8718   ; de 4
	call 0005ch		;871b   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM
	pop hl			;871e   ; la VRAM...
	ld bc,00020h		;871f   ; ...una fila mas abajo
	add hl,bc			;8722
	ex de,hl			;8723   ; en DE
	pop hl			;8724   ; la copia...
	add hl,bc			;8725   ; ...una fila mas abajo
	pop bc			;8726
	djnz L_8715		;8727   ; las 4
	ret			;8729   ; listo

; ----------------------------------------------------------------------
; DATOS explosion_nave: Los 3 dibujos de la explosion de la nave, 4 x 4
;   caracteres cada uno
;   0x872a..0x875a  (48 bytes)
DATA_explosion_nave:
	defb 0c8h,0cch,0d2h,0cah,0d0h,0d4h,0d6h,0ceh,0cdh,0d5h,0d7h,0d3h,0c9h,0d1h,0cfh,0cbh	; 872a  ................
	defb 0d8h,0dch,0e2h,0dah,0e0h,0e4h,0e6h,0deh,0ddh,0e5h,0e7h,0e3h,0d9h,0e1h,0dfh,0dbh	; 873a  ................
	defb 0e8h,0ech,0f2h,0eah,0f0h,0f4h,0f6h,0eeh,0edh,0f5h,0f7h,0f3h,0e9h,0f1h,0efh,0ebh	; 874a  ................

; ======================================================================
; CODIGO 0x875a..0x8827  (205 bytes)
; ======================================================================


explosiones_enemigos:		; El anillo de 4 explosiones de 0xE100 ([cuenta][puntos][y][x]) con sus sprites de 0xE7E0
	ld hl,0e100h		;875a   ; el anillo
	ld de,0e7e0h		;875d   ; sus sprites
	ld b,004h		;8760   ; 4
L_8762:
	push bc			;8762   ; guardados
	push hl			;8763
	push de			;8764
	ld a,(hl)			;8765   ; la cuenta
	and a			;8766   ; libre?
	jp z,L_87FD		;8767   ; si: la siguiente
	cp 0ffh		;876a   ; 0xFF: empieza, 23 cuadros, con el dibujo 0xA0 en blanco
	jr z,L_879C		;876c   ; 0xFF: empieza
	dec a			;876e   ; menos uno
	ld (hl),a			;876f   ; la cuenta
	jr z,explosion_fin		;8770   ; 0: acabada
	inc e			;8772   ; a 18, 12 y 6 cuadros, los dibujos 0xA4, 0xA8 y 0xAC
	inc e			;8773   ; ...+2
	cp 012h		;8774   ; a 18?
	jr z,L_8793		;8776   ; si
	cp 00ch		;8778   ; a 12?
	jr z,L_878A		;877a   ; si
	cp 006h		;877c   ; a 6?
	jp nz,L_87FD		;877e   ; no: nada
	ld a,0ach		;8781   ; el dibujo 0xAC
	ld (de),a			;8783   ; al sprite
	inc de			;8784   ; +3
	ld a,00fh		;8785   ; blanco
	ld (de),a			;8787
	jr L_87FD		;8788   ; sigue
L_878A:
	ld a,0a8h		;878a   ; el dibujo 0xA8
	ld (de),a			;878c   ; al sprite
	inc de			;878d   ; +3
	ld a,00fh		;878e   ; blanco
	ld (de),a			;8790
	jr L_87FD		;8791   ; sigue
L_8793:
	ld a,0a4h		;8793   ; el dibujo 0xA4
	ld (de),a			;8795   ; al sprite
	inc de			;8796   ; +3
	ld a,00fh		;8797   ; blanco
	ld (de),a			;8799
	jr L_87FD		;879a   ; sigue
L_879C:
	ld (hl),017h		;879c   ; 23 cuadros
	inc l			;879e   ; +1...
	inc l			;879f   ; ...+2
	ld a,(hl)			;87a0   ; la y...
	ld (de),a			;87a1   ; ...al sprite
	inc l			;87a2   ; +3
	inc e			;87a3
	ld a,(hl)			;87a4   ; la x...
	ld (de),a			;87a5   ; ...al sprite
	inc e			;87a6
	ld a,0a0h		;87a7   ; el dibujo 0xA0
	ld (de),a			;87a9   ; al sprite
	inc e			;87aa
	ld a,00fh		;87ab   ; blanco
	ld (de),a			;87ad
	jr L_87FD		;87ae   ; sigue
explosion_fin:		; Fin de la explosion: si el premio tiene cartel (tabla 0x8827), sale 60 cuadros en uno de los 4 sprites de 0xE7F0
	ld a,0e0h		;87b0   ; y = 0xE0...
	ld (de),a			;87b2   ; ...el sprite fuera
	inc l			;87b3   ; +1
	ld a,(hl)			;87b4   ; el premio
	ld (hl),000h		;87b5   ; y se quita
	cp 00fh		;87b7   ; 15 o mas?...
	jr nc,L_87FD		;87b9   ; ...sin cartel
	add a,a			;87bb   ; x 2
	ld de,08827h		;87bc   ; la tabla de carteles
	add a,e			;87bf
	ld e,a			;87c0
	jr nc,L_87C4		;87c1
	inc d			;87c3
L_87C4:
	ld a,(de)			;87c4   ; el dibujo
	and a			;87c5   ; 0?...
	jr z,L_87FD		;87c6   ; ...sin cartel
	inc hl			;87c8   ; +2
	ld c,a			;87c9   ; en C
	inc de			;87ca   ; el color...
	ld a,(de)			;87cb
	ld b,a			;87cc   ; ...en B
	push hl			;87cd   ; guardados
	push bc			;87ce
	ld hl,0e111h		;87cf   ; el turno de los carteles
	ld de,0e7f0h		;87d2   ; sus sprites
	ld a,(hl)			;87d5   ; el turno...
	inc a			;87d6   ; ...+ 1...
	and 003h		;87d7   ; ...de 0 a 3
	ld (hl),a			;87d9   ; apuntado
	inc hl			;87da   ; las cuentas (0xE112)
	ld b,a			;87db   ; en B
	add a,a			;87dc   ; x 4...
	add a,a			;87dd
	add a,e			;87de   ; ...+ 0xE7F0:...
	ld e,a			;87df   ; ...su sprite
	ld a,b			;87e0   ; el turno...
	add a,l			;87e1   ; ...+ 0xE112:...
	ld l,a			;87e2   ; ...su cuenta
	jr nc,L_87E6		;87e3
	inc h			;87e5
L_87E6:
	ld (hl),03ch		;87e6   ; 60 cuadros
	pop bc			;87e8   ; recupera
	pop hl			;87e9
	ld a,(hl)			;87ea   ; un poco mas abajo (y + 4)
	add a,004h		;87eb   ; + 4
	cp 0f0h		;87ed   ; 0xF0 o mas?
	jr c,L_87F2		;87ef   ; no
	xor a			;87f1   ; si: 0
L_87F2:
	ld (de),a			;87f2   ; la y
	inc l			;87f3   ; +3
	inc e			;87f4   ; +1
	ld a,(hl)			;87f5   ; la x...
	ld (de),a			;87f6   ; ...al sprite
	inc e			;87f7   ; +2
	ld a,c			;87f8   ; el dibujo
	ld (de),a			;87f9   ; al sprite
	inc e			;87fa   ; +3
	ld a,b			;87fb   ; el color
	ld (de),a			;87fc   ; al sprite
L_87FD:
	pop de			;87fd   ; recupera
	pop hl			;87fe
	ld a,e			;87ff   ; el sprite siguiente
	add a,004h		;8800
	ld e,a			;8802
	ld a,l			;8803   ; la explosion siguiente
	add a,004h		;8804
	ld l,a			;8806
	pop bc			;8807   ; la cuenta
	dec b			;8808   ; menos una
	jp nz,L_8762		;8809   ; las 4
carteles:		; Los 4 carteles de puntos (0xE112-0xE115) se van al acabar su cuenta
	ld b,004h		;880c   ; 4 carteles
	ld hl,0e112h		;880e   ; sus cuentas
	ld de,0e7f0h		;8811   ; sus sprites
L_8814:
	ld a,(hl)			;8814   ; la cuenta
	and a			;8815   ; libre?
	jr z,L_881E		;8816   ; si
	dec (hl)			;8818   ; menos uno
	jr nz,L_881E		;8819   ; aun no
	ld a,0e0h		;881b   ; acabada:...
	ld (de),a			;881d   ; ...el sprite fuera
L_881E:
	inc l			;881e   ; la siguiente
	inc e			;881f   ; el sprite...
	inc e			;8820   ; ...siguiente...
	inc e			;8821
	inc e			;8822
	djnz L_8814		;8823   ; los 4
	jr $+32		;8825   ; al final de la tarea (0x8845)

; ----------------------------------------------------------------------
; DATOS carteles_puntos: Por cada premio de 0x85C7: [dibujo][color] del
;   cartel, 0 = sin cartel: 400, 800, 1600, 1000, 1000, 1500, 2000, 3000
;   0x8827..0x8845  (30 bytes)
DATA_carteles_puntos:
	defb 000h,000h,000h,000h,000h,000h,0d4h,00eh,0d8h,00bh,0e4h,00ah,000h,000h,000h,000h	; 8827  ................
	defb 000h,000h,0dch,00ch,000h,000h,0dch,007h,0e0h,005h,0e8h,00dh,0ech,009h	; 8837  ..............

; ======================================================================
; CODIGO 0x8845..0x88c8  (131 bytes)
; ======================================================================


rayo:		; Tarea 4: el rayo tractor (0xE120: estado 1 abriendose, 2 abierto, 3 cerrandose; +1 x; +2 cuenta; +3 cada cuantos cuadros; +4 largo); sin rayo, las explosiones
	ld hl,0e120h		;8845
	ld a,(hl)			;8848   ; el estado
	and a			;8849   ; sin rayo?...
	jp z,explosiones		;884a   ; ...las explosiones
	ld a,(0e7b4h)		;884d   ; sin nave, el rayo se cierra
	cp 0e0h		;8850   ; sin nave?
	jr nz,L_8856		;8852   ; no
	ld (hl),003h		;8854   ; si: cerrandose
L_8856:
	ld a,(hl)			;8856   ; el estado
	cp 002h		;8857   ; 2: abierto?...
	jr z,$+118		;8859   ; ...0x88CF
	ld b,a			;885b   ; la columna del rayo: (x - 12) / 8
	inc hl			;885c   ; +1
	ld a,(hl)			;885d   ; la x
	inc hl			;885e   ; +2
	sub 00ch		;885f   ; - 12...
	srl a		;8861   ; .../ 8...
	srl a		;8863
	srl a		;8865
	ld c,a			;8867   ; ...en C
	inc (hl)			;8868   ; un paso cada 0xE123 cuadros (de la tabla de fases)
	ld a,(hl)			;8869
	inc hl			;886a   ; +3
	cp (hl)			;886b   ; llegado?
	jp c,explosiones		;886c   ; no: las explosiones
	dec hl			;886f   ; +2
	ld (hl),000h		;8870   ; a 0
	inc hl			;8872   ; +3...
	inc hl			;8873   ; ...+4: el largo
	ld a,b			;8874   ; cerrandose: una fila menos cada paso; a 0 se acaba el rayo y su sonido
	dec a			;8875   ; 1:...
	jr z,rayo_abre		;8876   ; ...abriendose
	ld a,(hl)			;8878   ; el largo
	and a			;8879   ; 0?
	jr nz,L_8884		;887a   ; no
	ld (0e120h),a		;887c   ; si: sin rayo...
	ld (0e1b8h),a		;887f   ; ...y sin sonido
	jr L_8885		;8882   ; sigue
L_8884:
	dec (hl)			;8884   ; una fila menos
L_8885:
	rrca			;8885   ; la fila que se borra: 0x19E0 + largo x 32 + columna, 6 de ancho, desde la copia del fondo
	rrca			;8886
	rrca			;8887
	add a,c			;8888   ; ...+ la columna...
	ld hl,019e0h		;8889   ; ...+ 0x19E0
	add a,l			;888c
	ld l,a			;888d
	jr nc,L_8891		;888e
	inc h			;8890
L_8891:
	ex de,hl			;8891   ; en DE
	ld bc,00006h		;8892   ; 6 de ancho
	call fondo_repone		;8895   ; el fondo repuesto
	jp explosiones		;8898   ; y las explosiones
rayo_abre:		; Abriendose: una fila mas por paso, con los 6 caracteres de esa fila (tabla 0x88C8); con 6, abierto (estado 2)
	ld a,(hl)			;889b   ; el largo
	ld b,a			;889c   ; en B
	cp 006h		;889d   ; 6?
	jr c,L_88A8		;889f   ; no
	ld a,002h		;88a1   ; si: abierto
	ld (0e120h),a		;88a3
	jr L_88A9		;88a6   ; sigue
L_88A8:
	inc (hl)			;88a8   ; una fila mas
L_88A9:
	ld a,b			;88a9   ; el largo...
	rrca			;88aa   ; ...x 32...
	rrca			;88ab
	rrca			;88ac
	add a,c			;88ad   ; ...+ la columna...
	ld hl,019e0h		;88ae   ; ...+ 0x19E0
	add a,l			;88b1
	ld l,a			;88b2
	jr nc,L_88B6		;88b3
	inc h			;88b5
L_88B6:
	ld a,b			;88b6   ; el largo...
	ld de,088c8h		;88b7   ; ...en la tabla
	add a,e			;88ba
	ld e,a			;88bb
	jr nc,L_88BF		;88bc
	inc d			;88be
L_88BF:
	ld a,(de)			;88bf   ; el primer caracter
	ld b,006h		;88c0   ; 6 seguidos
	call caracteres_seguidos		;88c2   ; a la pantalla
	jp explosiones		;88c5   ; y las explosiones

; ----------------------------------------------------------------------
; DATOS rayo_caracteres: El primero de los 6 caracteres de cada fila del rayo:
;   0x98, 0x90, 0x96, 0x9C, 0xA2, 0xA8, 0xAE
;   0x88c8..0x88cf  (7 bytes)
DATA_rayo_caracteres:
	defb 098h,090h,096h,09ch,0a2h,0a8h,0aeh	; 88c8

; ======================================================================
; CODIGO 0x88cf..0x891b  (76 bytes)
; ======================================================================


rayo_abierto:		; Estado 2: 120 cuadros abierto y despues se cierra
	inc hl			;88cf   ; +2:...
	inc hl			;88d0
	inc (hl)			;88d1   ; ...la cuenta + 1
	ld a,(hl)			;88d2
	cp 078h		;88d3   ; 120?
	jp c,explosiones		;88d5   ; no: las explosiones
	ld (hl),000h		;88d8   ; a 0
	dec hl			;88da   ; +0...
	dec hl			;88db
	ld (hl),003h		;88dc   ; ...= 3: cerrandose
	jp explosiones		;88de   ; y las explosiones
pantalla_partida:		; La pantalla de juego: limpia, HIGH SCORE / SCORE a la derecha (0x461B) y las naves de reserva
	call pantalla_limpia		;88e1   ; la pantalla limpia
	ld hl,0461bh		;88e4   ; los textos
	ld b,003h		;88e7   ; 3
L_88E9:
	push bc			;88e9
	call texto		;88ea   ; a la pantalla
	pop bc			;88ed
	djnz L_88E9		;88ee   ; los 3
	call naves_pinta		;88f0   ; las naves de reserva
	ret			;88f3   ; listo
titulo:		; El titulo: estrellas a velocidad 4, sonido callado, VDP en SCREEN 1, el fondo de estrellas en todo el ancho, los marcadores y los 10 textos de 0x891B
	ld a,004h		;88f4   ; velocidad 4...
	ld (0e060h),a		;88f6   ; ...para las estrellas
	call letras_titulo		;88f9   ; las letras
	call vdp_titulo		;88fc   ; el VDP en SCREEN 1
	call fondo_titulo		;88ff   ; el fondo de estrellas
	ld hl,01845h		;8902   ; los puntos en 0x1845
	call L_8646		;8905   ; (a mitad de puntos_pinta)
	ld hl,01852h		;8908   ; el record en 0x1852
	call L_863E		;890b   ; (a mitad de record_pinta)
	ld hl,0891bh		;890e   ; los textos
	ld b,00ah		;8911   ; 10
L_8913:
	push bc			;8913
	call texto		;8914   ; a la pantalla
	pop bc			;8917
	djnz L_8913		;8918   ; los 10
	ret			;891a   ; listo

; ----------------------------------------------------------------------
; DATOS textos_titulo: 10 textos [VRAM][largo][caracteres]: SCORE, HI-SCORE,
;   PUSH SPACE KEY, el logotipo namcot (0x28-0x2F), la linea del copyright,
;   ALL RIGHTS RESERVED y las 4 filas de las letras grandes de GALAGA
;   0x891b..0x89e5  (202 bytes)
DATA_textos_titulo:
	defb 026h,018h,005h,013h,003h,00fh,012h,005h,031h,018h,008h,008h,009h,01bh,013h,003h	; 891b  &.......1.......
	defb 00fh,012h,005h,068h,019h,00eh,080h,085h,083h,078h,025h,083h,080h,071h,073h,075h	; 892b  ...h.....x%..qsu
	defb 000h,07bh,075h,089h,0ebh,019h,008h,028h,029h,02ah,02bh,02ch,02dh,02eh,02fh,064h	; 893b  .{u....()*+,-./d
	defb 01ah,016h,05fh,000h,031h,039h,038h,031h,026h,031h,039h,038h,034h,000h,04eh,041h	; 894b  .._.1981&1984.NA
	defb 04dh,043h,04fh,000h,04ch,054h,044h,05dh,0a6h,01ah,013h,041h,04ch,04ch,000h,052h	; 895b  MCO.LTD]...ALL.R
	defb 049h,047h,048h,054h,053h,000h,052h,045h,053h,045h,052h,056h,045h,044h,0a4h,018h	; 896b  IGHTS.RESERVED..
	defb 018h,025h,0a1h,0a2h,0a3h,000h,0b1h,0b2h,0b3h,000h,0c1h,025h,023h,000h,0b1h,0b2h	; 897b  .%.........%#...
	defb 0b3h,025h,0a1h,0a2h,0a3h,000h,0b1h,0b2h,0b3h,0c4h,018h,018h,0a4h,0a5h,0a6h,0a7h	; 898b  .%..............
	defb 0b4h,0b5h,000h,0b7h,000h,0c5h,026h,020h,0b4h,0b5h,024h,0b7h,0a4h,0a5h,0a6h,0a7h	; 899b  ......& ..$.....
	defb 0b4h,0b5h,000h,0b7h,0e4h,018h,018h,0a8h,0a9h,000h,0abh,0b8h,0b9h,0bah,0bbh,000h	; 89ab  ................
	defb 0c9h,027h,021h,0b8h,0b9h,0bah,0bbh,0a8h,0a9h,000h,0abh,0b8h,0b9h,0bah,0bbh,004h	; 89bb  .'!.............
	defb 019h,018h,000h,0adh,0aeh,0afh,0bch,0bdh,027h,0bfh,000h,0cdh,0ceh,0cfh,0bch,0bdh	; 89cb  ........'.......
	defb 000h,0bfh,000h,0adh,0aeh,0afh,0bch,0bdh,027h,0bfh	; 89db  ........'.

; ======================================================================
; CODIGO 0x89e5..0x8ab2  (205 bytes)
; ======================================================================


sprites_fuera:		; Los 32 sprites de 0xE780 fuera de la pantalla (y = 0xE0)
	ld hl,0e780h		;89e5   ; los sprites
	ld b,020h		;89e8   ; 32
L_89EA:
	ld (hl),0e0h		;89ea   ; y = 0xE0: fuera
	ld a,l			;89ec   ; el siguiente...
	add a,004h		;89ed   ; ...4 mas alla
	ld l,a			;89ef
	djnz L_89EA		;89f0   ; los 32
	ret			;89f2   ; listo
pantalla_limpia:		; R1 = 0x82 (pantalla apagada) y la tabla de nombres a 0
	ld bc,08201h		;89f3   ; R1 = 0x82
	call 00047h		;89f6   ; BIOS WRTVDP - Writes data in the VDP-register | WRTVDP
	ld hl,01800h		;89f9   ; la tabla de nombres
	ld bc,00300h		;89fc   ; 768 bytes
	xor a			;89ff   ; a 0
	call 00056h		;8a00   ; BIOS FILVRM - Fills VRAM with value | FILVRM
fondo_pinta:		; La copia del fondo (0xEF00) a la tabla de nombres: 24 filas de 25 columnas (las 7 de la derecha son del marcador); la copia tiene 8 filas (256 bytes) que se repiten tres veces
	ld b,018h		;8a03   ; 24 filas
	ld hl,0ef00h		;8a05   ; la copia
	ld de,01800h		;8a08   ; la tabla de nombres
L_8A0B:
	push bc			;8a0b   ; guardados
	push de			;8a0c
	push hl			;8a0d
	ld bc,00019h		;8a0e   ; 25 columnas
	call 0005ch		;8a11   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM
	pop hl			;8a14   ; la copia...
	ld a,l			;8a15   ; ...una fila mas abajo...
	add a,020h		;8a16
	ld l,a			;8a18   ; ...(da la vuelta a las 8)
	pop de			;8a19   ; la VRAM...
	ld a,020h		;8a1a   ; ...una fila mas abajo
	add a,e			;8a1c
	ld e,a			;8a1d
	jr nc,L_8A21		;8a1e
	inc d			;8a20
L_8A21:
	pop bc			;8a21
	djnz L_8A0B		;8a22   ; las 24
	ret			;8a24   ; listo
fondo_titulo:		; En el titulo, las 16 primeras columnas de cada fila de la copia, dos veces: estrellas en todo el ancho
	ld b,018h		;8a25
	ld hl,0ef00h		;8a27   ; la copia
	ld de,01800h		;8a2a   ; la tabla de nombres
L_8A2D:
	push bc			;8a2d
	ld bc,00010h		;8a2e   ; 16 columnas
	push hl			;8a31   ; guardados
	push de			;8a32
	push bc			;8a33
	call 0005ch		;8a34   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM
	pop bc			;8a37   ; los 16
	pop hl			;8a38   ; la VRAM...
	add hl,bc			;8a39   ; ...+ 16
	ex de,hl			;8a3a   ; en DE
	pop hl			;8a3b   ; la misma fila de la copia
	push hl			;8a3c   ; guardados
	push de			;8a3d
	push bc			;8a3e
	call 0005ch		;8a3f   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM
	pop bc			;8a42
	pop hl			;8a43
	add hl,bc			;8a44   ; la VRAM + 16:...
	ex de,hl			;8a45   ; ...la fila siguiente
	pop hl			;8a46   ; la copia...
	ld a,l			;8a47   ; ...una fila...
	add a,020h		;8a48   ; ...mas abajo
	ld l,a			;8a4a
	pop bc			;8a4b
	djnz L_8A2D		;8a4c   ; las 24
	ret			;8a4e   ; listo
cifras_grandes:		; B bytes BCD de DE en la VRAM HL con las cifras de la segunda fuente (0x60); C = cuantos ceros a la izquierda se dejan en blanco
	exx			;8a4f
	ld c,060h		;8a50   ; la segunda fuente
	jr L_8A57		;8a52   ; sigue
cifras:		; Lo mismo con las cifras de la fuente ASCII (0x30)
	exx			;8a54
	ld c,030h		;8a55   ; la fuente ASCII
L_8A57:
	exx			;8a57
L_8A58:
	ld a,(de)			;8a58   ; el byte
	exx			;8a59
	ld b,002h		;8a5a   ; 2 cifras
L_8A5C:
	rrca			;8a5c   ; la de arriba...
	rrca			;8a5d
	rrca			;8a5e
	rrca			;8a5f
	push af			;8a60   ; (guardado)
	and 00fh		;8a61   ; ...0-9
	exx			;8a63
	jr z,L_8A78		;8a64   ; cero
	ld c,000h		;8a66   ; otra cifra: ya no hay blancos
L_8A68:
	exx			;8a68
	add a,c			;8a69   ; + la fuente
	exx			;8a6a
L_8A6B:
	call 0004dh		;8a6b   ; BIOS WRTVRM - Writes data in VRAM | WRTVRM
	inc hl			;8a6e   ; la siguiente posicion
	exx			;8a6f
	pop af			;8a70   ; la de abajo
	djnz L_8A5C		;8a71   ; las 2
	exx			;8a73
	inc de			;8a74   ; el siguiente byte
	djnz L_8A58		;8a75   ; los B
	ret			;8a77   ; listo
L_8A78:
	dec c			;8a78   ; cero a la izquierda: en blanco mientras queden de C
	jp m,L_8A68		;8a79   ; se acabaron los blancos: un 0
	jr L_8A6B		;8a7c   ; blanco (A = 0)
texto:		; Un texto [VRAM][largo][caracteres] a la VRAM; vuelve con HL detras del texto (se pueden encadenar)
	ld e,(hl)			;8a7e   ; la VRAM
	inc hl			;8a7f
	ld d,(hl)			;8a80
	inc hl			;8a81   ; el largo
	ld b,000h		;8a82
	ld c,(hl)			;8a84
	inc hl			;8a85   ; los caracteres
	push hl			;8a86   ; guardados
	push bc			;8a87
	call 0005ch		;8a88   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM
	pop bc			;8a8b   ; recupera
	pop hl			;8a8c
	add hl,bc			;8a8d   ; detras del texto
	ret			;8a8e   ; listo
texto_borra:		; Borra un texto reponiendo el fondo de la copia de 0xEF00
	ld e,(hl)			;8a8f   ; la VRAM
	inc hl			;8a90
	ld d,(hl)			;8a91
	inc hl			;8a92
	ld c,(hl)			;8a93   ; el largo
	ld b,000h		;8a94
fondo_repone:		; BC nombres de la VRAM DE desde la copia del fondo
	ld l,e			;8a96   ; la copia...
	ld h,0efh		;8a97   ; ...en 0xEFxx
	jp 0005ch		;8a99   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM
vdp_titulo:		; Los 8 registros del VDP del titulo (0x8ABA): SCREEN 1
	ld hl,08abah		;8a9c   ; los del titulo
	jr L_8AA4		;8a9f   ; sigue
vdp_partida:		; Los 8 registros del VDP de la partida (0x8AB2): SCREEN 2
	ld hl,08ab2h		;8aa1   ; los de la partida
L_8AA4:
	ld bc,00800h		;8aa4   ; 8 registros, desde R0
L_8AA7:
	push bc			;8aa7   ; guardados
	ld b,(hl)			;8aa8   ; el valor
	call 00047h		;8aa9   ; BIOS WRTVDP - Writes data in the VDP-register | WRTVDP
	pop bc			;8aac
	inc hl			;8aad   ; el siguiente
	inc c			;8aae   ; el registro siguiente
	djnz L_8AA7		;8aaf   ; los 8
	ret			;8ab1   ; listo

; ----------------------------------------------------------------------
; DATOS registros_vdp: Partida: 02 82 06 FF 03 36 07 00 (SCREEN 2, sprites de
;   16 x 16, nombres 0x1800, colores 0x2000, patrones 0x0000, SAT 0x1B00,
;   dibujos de sprite 0x3800); titulo: 00 82 06 70 00 36 07 00 (SCREEN 1,
;   colores 0x1C00)
;   0x8ab2..0x8ac2  (16 bytes)
DATA_registros_vdp:
	defb 002h,082h,006h,0ffh,003h,036h,007h,000h,000h,082h,006h,070h,000h,036h,007h,000h	; 8ab2  .....6.....p.6..

; ======================================================================
; CODIGO 0x8ac2..0x8bc8  (262 bytes)
; ======================================================================


azar:		; Numero al azar: 0xE007-0xE008; L = 5 L + 1, H corrido con un bit de realimentacion; A = H xor L
	exx			;8ac2   ; (a los otros)
	ld hl,(0e007h)		;8ac3   ; la semilla
	ld a,l			;8ac6   ; L...
	add a,a			;8ac7   ; ...x 4...
	add a,a			;8ac8
	add a,l			;8ac9   ; ...+ L...
	inc a			;8aca   ; ...+ 1
	ld l,a			;8acb   ; L nuevo
	ld a,h			;8acc
	sla h		;8acd   ; H x 2
	ld a,000h		;8acf   ; A = 0
	ld b,a			;8ad1   ; B = 0
	rla			;8ad2   ; A = el bit que sale
	bit 5,h		;8ad3   ; bit 5 de H...
	jr nz,L_8AD8		;8ad5   ; ...a 1: B = 0
	inc b			;8ad7   ; a 0: B = 1
L_8AD8:
	xor b			;8ad8   ; la realimentacion
	add a,h			;8ad9   ; + H
	ld h,a			;8ada   ; H nuevo
	xor l			;8adb   ; A = H xor L
	ld (0e007h),hl		;8adc   ; la semilla nueva
	exx			;8adf   ; (a los de antes)
	ret			;8ae0   ; listo
borra_bloques:		; Pone a cero B bloques de 16 bytes por debajo de HL, a golpe de push
	ld (0e005h),sp		;8ae1   ; la pila, guardada
	ld sp,hl			;8ae5   ; la pila en HL
	ld hl,00000h		;8ae6   ; ceros
L_8AE9:
	push hl			;8ae9   ; 16 bytes...
	push hl			;8aea
	push hl			;8aeb
	push hl			;8aec
	push hl			;8aed
	push hl			;8aee
	push hl			;8aef
	push hl			;8af0
	djnz L_8AE9		;8af1   ; ...B veces
	ld sp,(0e005h)		;8af3   ; la pila de antes
	ret			;8af7   ; listo
despacha:		; Salta a la direccion numero A de la tabla HL
	add a,a			;8af8   ; x 2...
	add a,l			;8af9   ; ...+ la tabla
	ld l,a			;8afa
	jr nc,L_8AFE		;8afb
	inc h			;8afd
L_8AFE:
	ld a,(hl)			;8afe   ; la direccion
	inc hl			;8aff
	ld h,(hl)			;8b00
	ld l,a			;8b01
	jp (hl)			;8b02   ; alli

; ----------------------------------------------------------------------
; ===== LOS RESULTADOS =====
; ----------------------------------------------------------------------
a_bcd:		; HL en binario a BCD: A = las decenas de millar, DE = el resto (0-9999) en BCD, doblando en BCD bit a bit
	xor a			;8b03   ; A = 0
	ld de,02710h		;8b04   ; 10000
L_8B07:
	sbc hl,de		;8b07   ; menos 10000
	jr c,L_8B0E		;8b09   ; no cabe
	inc a			;8b0b   ; una mas
	jr L_8B07		;8b0c   ; otra vez
L_8B0E:
	add hl,de			;8b0e   ; lo que sobra
	ex de,hl			;8b0f   ; en DE
	ex af,af'			;8b10   ; las decenas de millar, a un lado
	ld hl,00000h		;8b11   ; el resultado, 0
	ld bc,00001h		;8b14   ; el peso, 1 en BCD
L_8B17:
	ld a,d			;8b17   ; quedan bits?
	or e			;8b18
	jr z,L_8B33		;8b19   ; no: listo
	srl d		;8b1b   ; el bit de abajo...
	rr e		;8b1d   ; ...fuera
	jr nc,L_8B29		;8b1f   ; 0: no suma
	ld a,l			;8b21   ; 1: el resultado...
	add a,c			;8b22   ; ...+ el peso...
	daa			;8b23   ; ...en BCD...
	ld l,a			;8b24
	ld a,h			;8b25
	adc a,b			;8b26   ; ...con el acarreo
	daa			;8b27
	ld h,a			;8b28
L_8B29:
	ld a,c			;8b29   ; el peso...
	add a,c			;8b2a   ; ...doblado...
	daa			;8b2b   ; ...en BCD...
	ld c,a			;8b2c
	ld a,b			;8b2d
	adc a,b			;8b2e   ; ...con el acarreo
	daa			;8b2f
	ld b,a			;8b30
	jr L_8B17		;8b31   ; el siguiente bit
L_8B33:
	ex af,af'			;8b33   ; A = las decenas de millar
	ex de,hl			;8b34   ; DE = el resultado
	ret			;8b35   ; listo
resultados_cuenta:		; Disparos hechos (0xE0F0) a 0xE0F6-0xE0F8 y aciertos = hechos - perdidos (0xE0F0 - 0xE0F2) a 0xE0F9-0xE0FB, en BCD
	ld hl,(0e0f0h)		;8b36   ; los disparos hechos
	push hl			;8b39   ; guardados
	call a_bcd		;8b3a   ; en BCD
	ld hl,0e0f6h		;8b3d   ; en 0xE0F6
	ld (hl),a			;8b40
	inc hl			;8b41
	ld (hl),d			;8b42   ; ...
	inc hl			;8b43
	ld (hl),e			;8b44
	pop hl			;8b45   ; los hechos
	ld de,(0e0f2h)		;8b46   ; los perdidos
	xor a			;8b4a   ; sin acarreo
	sbc hl,de		;8b4b   ; los aciertos
	call a_bcd		;8b4d   ; en BCD
	ld hl,0e0f9h		;8b50   ; en 0xE0F9
	ld (hl),a			;8b53
	inc hl			;8b54
	ld (hl),d			;8b55
	inc hl			;8b56
	ld (hl),e			;8b57
	ret			;8b58   ; listo
porcentaje:		; Aciertos / disparos en BCD por restas: la parte entera (0xE0FE) y una decima (0xE0FF, nibble alto)
	ld de,0e0fch		;8b59   ; el resultado
	ld hl,0e0f8h		;8b5c   ; los disparos (acaba en 0xE0F8)
	call cinco_ceros		;8b5f   ; ninguno?
	and a			;8b62
	ret z			;8b63   ; si: nada
	ld bc,00000h		;8b64   ; B y C = 0
L_8B67:
	call resta_bcd		;8b67   ; resta
	jr c,L_8B6F		;8b6a   ; no cabia
	inc b			;8b6c   ; una vez mas
	jr L_8B67		;8b6d   ; otra vez
L_8B6F:
	call suma_bcd4		;8b6f   ; lo que sobro, de vuelta
	inc de			;8b72   ; (x 10)
L_8B73:
	call resta_bcd		;8b73   ; resta
	jr c,L_8B7B		;8b76   ; no cabia
	inc c			;8b78   ; una decima mas
	jr L_8B73		;8b79   ; otra vez
L_8B7B:
	call a_bcd_byte		;8b7b   ; la parte entera en BCD
	ld d,a			;8b7e   ; en D
	ld b,c			;8b7f   ; la decima
	call a_bcd_byte		;8b80   ; en BCD
	rrca			;8b83   ; al nibble alto
	rrca			;8b84
	rrca			;8b85
	rrca			;8b86
	ld hl,0e0feh		;8b87   ; en 0xE0FE
	ld (hl),d			;8b8a   ; la parte entera
	inc hl			;8b8b
	ld (hl),a			;8b8c   ; la decima
	ret			;8b8d   ; listo
a_bcd_byte:		; B en BCD (sumando 1 con daa B veces)
	ld a,b			;8b8e   ; B
	and a			;8b8f   ; 0: listo
	ret z			;8b90
	xor a			;8b91   ; 0
L_8B92:
	add a,001h		;8b92   ; + 1...
	daa			;8b94   ; ...en BCD
	djnz L_8B92		;8b95   ; B veces
	ret			;8b97   ; listo
cinco_ceros:		; Z si los 5 bytes que acaban en HL son 0
	push hl			;8b98   ; guardados
	push bc			;8b99
	xor a			;8b9a   ; 0
	ld b,005h		;8b9b   ; 5 bytes
L_8B9D:
	or (hl)			;8b9d   ; juntos
	dec hl			;8b9e   ; hacia atras
	djnz L_8B9D		;8b9f   ; los 5
	pop bc			;8ba1   ; recupera
	pop hl			;8ba2
	ret			;8ba3   ; listo
resta_bcd:		; (DE) - (HL), 4 bytes BCD hacia atras; C si no cabia
	push bc			;8ba4   ; guardados
	push de			;8ba5
	push hl			;8ba6
	ld b,004h		;8ba7   ; 4 bytes
	xor a			;8ba9   ; sin acarreo
L_8BAA:
	ld a,(de)			;8baa   ; el byte...
	sbc a,(hl)			;8bab   ; ...menos el otro...
	daa			;8bac   ; ...en BCD
	ld (de),a			;8bad   ; guardado
	dec de			;8bae   ; hacia atras
	dec hl			;8baf
	djnz L_8BAA		;8bb0   ; los 4
	pop hl			;8bb2   ; recupera
	pop de			;8bb3
	pop bc			;8bb4
	ret			;8bb5   ; listo (C: no cabia)
suma_bcd4:		; (DE) + (HL), 4 bytes BCD hacia atras
	push bc			;8bb6   ; guardados
	push de			;8bb7
	push hl			;8bb8
	ld b,004h		;8bb9   ; 4 bytes
	xor a			;8bbb   ; sin acarreo
L_8BBC:
	ld a,(de)			;8bbc   ; el byte...
	adc a,(hl)			;8bbd   ; ...mas el otro...
	daa			;8bbe   ; ...en BCD
	ld (de),a			;8bbf   ; guardado
	dec de			;8bc0   ; hacia atras
	dec hl			;8bc1
	djnz L_8BBC		;8bc2   ; los 4
	pop hl			;8bc4   ; recupera
	pop de			;8bc5
	pop bc			;8bc6
	ret			;8bc7   ; listo

; ----------------------------------------------------------------------
; DATOS rutas: Las rutas de vuelo en bytes de ordenes (0x80-0x8F) y pasos:
;   bajadas de mariposas y abejas (0x8BC8, 0x8BEC), del jefe (0x8C18, 0x8C2E),
;   la nave capturada (0x8C55), las entradas de las oleadas...
;   0x8bc8..0x9003  (1083 bytes)
DATA_rutas:
	defb 089h,000h,084h,007h,085h,004h,084h,001h,088h,001h,0ceh,002h,004h,004h,084h,00bh	; 8bc8  ................
	defb 058h,0c3h,004h,0c5h,02fh,0cbh,028h,08ch,0cbh,028h,084h,00bh,0c8h,08bh,08dh,0c4h	; 8bd8  X.../.(..(......
	defb 050h,082h,0d4h,08bh,089h,000h,084h,007h,085h,004h,084h,001h,088h,001h,0ceh,002h	; 8be8  P...............
	defb 082h,006h,08ch,082h,006h,08ch,082h,006h,08ch,088h,001h,082h,0f8h,08bh,084h,00bh	; 8bf8  ................
	defb 038h,0c4h,00fh,050h,0c9h,025h,058h,0c4h,005h,084h,00bh,0c8h,08bh,08ch,08dh,083h	; 8c08  8..P.%X.........
	defb 089h,000h,084h,007h,088h,001h,0c5h,002h,0c8h,004h,030h,084h,00bh,068h,085h,010h	; 8c18  ..........0..h..
	defb 084h,001h,08eh,082h,040h,08ch,084h,007h,089h,000h,088h,001h,0c5h,002h,0c5h,004h	; 8c28  ....@...........
	defb 0c3h,013h,0d7h,004h,03eh,03eh,02ah,02ah,084h,00bh,0c8h,08bh,08ch,08dh,082h,051h	; 8c38  ....>>**.......Q
	defb 08ch,050h,0c3h,026h,0c3h,005h,082h,038h,08ch,08fh,082h,04ah,08ch,084h,00eh,03fh	; 8c48  .P.&...8...J...?
	defb 089h,000h,088h,001h,0c5h,002h,0c5h,004h,0c3h,013h,0d7h,004h,03eh,03eh,02ah,02ah	; 8c58  ............>>**
	defb 084h,00bh,0c8h,084h,010h,089h,000h,084h,00ch,084h,00eh,010h,085h,004h,084h,001h	; 8c68  ................
	defb 088h,001h,0ceh,002h,004h,084h,00bh,058h,0c4h,004h,0c5h,02fh,0cbh,028h,08ch,0cbh	; 8c78  .......X.../.(..
	defb 028h,084h,00bh,0c8h,08bh,08dh,0c4h,050h,082h,07ch,08ch,084h,00eh,008h,085h,004h	; 8c88  (......P.|......
	defb 084h,001h,088h,001h,0ceh,002h,004h,084h,00bh,058h,0c4h,004h,0c5h,02fh,0c2h,028h	; 8c98  .........X.../.(
	defb 048h,084h,005h,089h,000h,084h,00ch,085h,004h,084h,001h,088h,001h,0ceh,002h,084h	; 8ca8  H...............
	defb 00bh,054h,0c5h,004h,050h,050h,0c5h,02fh,0cbh,028h,08ch,0cbh,028h,084h,00bh,0c8h	; 8cb8  .T..PP./.(..(...
	defb 08bh,08dh,0c4h,050h,082h,07ch,08ch,085h,004h,084h,001h,088h,001h,0ceh,002h,084h	; 8cc8  ...P.|..........
	defb 00bh,054h,0c5h,004h,050h,0c6h,02fh,050h,084h,005h,085h,004h,084h,001h,088h,001h	; 8cd8  .T..P./P........
	defb 0ceh,002h,084h,00bh,054h,0c5h,004h,082h,0ddh,08ch,089h,000h,084h,00ch,085h,004h	; 8ce8  ....T...........
	defb 084h,001h,088h,001h,0ceh,002h,004h,084h,00bh,058h,0c4h,004h,0c5h,02fh,0cbh,028h	; 8cf8  .........X.../.(
	defb 08ch,0cbh,028h,084h,00bh,0c8h,08bh,08dh,0c4h,050h,082h,07ch,08ch,084h,00eh,001h	; 8d08  ..(......P.|....
	defb 085h,004h,084h,001h,088h,001h,0ceh,002h,004h,084h,00bh,058h,0c4h,004h,02fh,02fh	; 8d18  ...........X..//
	defb 082h,0eeh,05fh,084h,00eh,001h,085h,004h,084h,001h,088h,001h,0ceh,002h,004h,084h	; 8d28  .._.............
	defb 00bh,058h,0c4h,004h,02fh,082h,0eeh,05fh,086h,078h,087h,0efh,088h,002h,089h,010h	; 8d38  .X../.._.x......
	defb 0c5h,048h,0c2h,03fh,0cch,028h,0d3h,048h,084h,005h,086h,008h,087h,088h,088h,002h	; 8d48  .H.?.(.H........
	defb 089h,008h,0c2h,058h,0c5h,00dh,058h,058h,0cbh,004h,058h,058h,0c9h,008h,0c3h,050h	; 8d58  ...X..XX..XX...P
	defb 084h,005h,086h,050h,087h,0efh,088h,002h,089h,010h,0c4h,050h,01fh,01fh,085h,01dh	; 8d68  ...P.......P....
	defb 084h,001h,05fh,03fh,030h,0c3h,050h,084h,005h,086h,008h,087h,088h,088h,002h,089h	; 8d78  .._?0.P.........
	defb 008h,0cbh,048h,0d7h,011h,0c9h,048h,084h,005h,086h,050h,087h,0efh,088h,002h,089h	; 8d88  ..H...H...P.....
	defb 010h,0c4h,050h,0c5h,02fh,085h,008h,084h,001h,04fh,0c5h,00fh,0c8h,048h,084h,005h	; 8d98  ..P./....O...H..
	defb 086h,050h,087h,0efh,088h,002h,089h,010h,0c4h,050h,0c5h,00fh,085h,018h,084h,001h	; 8da8  .P.......P......
	defb 04fh,0c5h,02fh,0c8h,048h,084h,005h,086h,008h,087h,088h,088h,002h,089h,008h,0c3h	; 8db8  O./.H...........
	defb 050h,085h,018h,084h,001h,0c5h,02fh,05fh,0cbh,028h,058h,085h,008h,084h,001h,0cch	; 8dc8  P...../_.(X.....
	defb 048h,084h,005h,086h,078h,082h,0e2h,08dh,086h,048h,087h,0efh,088h,002h,089h,010h	; 8dd8  H...x....H......
	defb 05fh,085h,018h,084h,001h,0cbh,004h,0cbh,024h,0d7h,004h,0cbh,024h,0cbh,004h,085h	; 8de8  _.......$...$...
	defb 000h,084h,001h,05fh,084h,005h,086h,008h,087h,090h,088h,002h,089h,008h,0c4h,004h	; 8df8  ..._............
	defb 0c5h,050h,0c4h,024h,026h,026h,082h,026h,08eh,048h,0c3h,02dh,082h,026h,08eh,048h	; 8e08  .P.$&&.&.H.-.&.H
	defb 0c3h,02dh,082h,026h,08eh,0c6h,024h,0c5h,050h,0c4h,004h,000h,084h,005h,0c3h,026h	; 8e18  .-.&..$.P......&
	defb 058h,0cbh,026h,058h,0c3h,026h,083h,086h,060h,087h,0efh,088h,002h,089h,010h,048h	; 8e28  X.&X.&..`......H
	defb 0c5h,024h,0cbh,011h,0cbh,00fh,0cbh,00dh,0cbh,00bh,0cbh,008h,0cbh,006h,0cbh,004h	; 8e38  .$..............
	defb 0cbh,002h,084h,00eh,010h,088h,002h,085h,01ch,084h,001h,0cch,048h,084h,005h,086h	; 8e48  ............H...
	defb 008h,087h,088h,088h,002h,089h,005h,0c9h,048h,010h,010h,058h,055h,0cfh,006h,058h	; 8e58  ........H..XU..X
	defb 00fh,018h,055h,0cfh,006h,0c6h,04ch,0cfh,026h,058h,02fh,030h,010h,018h,05ch,05ch	; 8e68  ..U...L.&X/0..\\
	defb 084h,005h,086h,048h,087h,0efh,088h,002h,089h,010h,050h,082h,094h,08eh,082h,094h	; 8e78  ...H......P.....
	defb 08eh,082h,094h,08eh,05fh,085h,008h,084h,001h,058h,084h,005h,05fh,085h,008h,084h	; 8e88  ...._....X.._...
	defb 001h,05fh,085h,010h,084h,001h,083h,086h,008h,087h,090h,088h,002h,089h,006h,0c6h	; 8e98  ._..............
	defb 050h,0c9h,004h,058h,058h,0cah,024h,05fh,0cbh,003h,058h,0cbh,022h,050h,085h,000h	; 8ea8  P..XX.$_..X."P..
	defb 084h,001h,050h,084h,005h,086h,048h,087h,0efh,088h,002h,089h,010h,05fh,085h,018h	; 8eb8  ..P...H......_..
	defb 084h,001h,05fh,085h,00ch,084h,001h,0c7h,056h,085h,018h,084h,001h,0c8h,051h,084h	; 8ec8  .._.....V.....Q.
	defb 005h,086h,008h,087h,088h,088h,002h,089h,008h,0c5h,004h,0c5h,050h,0c8h,024h,052h	; 8ed8  ............P.$R
	defb 058h,0c5h,008h,052h,050h,0c8h,024h,0c5h,050h,0c5h,004h,084h,005h,086h,048h,087h	; 8ee8  X..RP.$.P.....H.
	defb 0efh,088h,002h,089h,010h,0c7h,04ah,0d7h,026h,0c2h,016h,0d7h,006h,0c2h,016h,084h	; 8ef8  ......J.&.......
	defb 005h,086h,008h,087h,088h,088h,002h,089h,008h,058h,0c2h,01bh,0d7h,008h,05bh,0c2h	; 8f08  .........X....[.
	defb 03bh,084h,005h,0f2h,00fh,0d1h,078h,088h,098h,0b8h,0a8h,098h,088h,078h,068h,058h	; 8f18  ;.....x......xhX
	defb 048h,0c0h,0c0h,0c0h,0c0h,008h,018h,028h,038h,048h,038h,028h,018h,008h,0b7h,0a7h	; 8f28  H......(8H8(....
	defb 097h,0f5h,0f2h,00fh,0d1h,0f5h,0f2h,00fh,0d1h,028h,048h,068h,078h,098h,0b8h,019h	; 8f38  .........(Hhx...
	defb 029h,0d6h,0c0h,0d1h,0a8h,098h,088h,078h,068h,058h,0f5h,0f2h,00fh,0d1h,038h,048h	; 8f48  )......xhX....8H
	defb 058h,0c0h,068h,078h,088h,0c0h,098h,0a8h,0b8h,0c0h,0c0h,0c0h,058h,068h,078h,0c0h	; 8f58  X.hx........Xhx.
	defb 088h,098h,0a8h,0c0h,0b8h,009h,019h,0c0h,0c0h,0c0h,078h,088h,098h,0c0h,0a8h,0b8h	; 8f68  ..........x.....
	defb 009h,0c0h,019h,029h,039h,0f5h,0f2h,00fh,0d1h,0f5h,0f2h,00fh,0d1h,078h,088h,098h	; 8f78  ...)9........x..
	defb 0c0h,0a8h,0b8h,009h,0c0h,019h,029h,039h,0f5h,0f2h,00eh,0d2h,078h,048h,068h,028h	; 8f88  ......)9....xHh(
	defb 048h,008h,028h,0b7h,0f0h,094h,08fh,0f2h,00eh,0d1h,008h,038h,068h,098h,009h,098h	; 8f98  H.(........8h...
	defb 068h,038h,0f0h,0a2h,08fh,0f2h,00eh,0d4h,048h,028h,048h,078h,0b8h,029h,029h,029h	; 8fa8  h8......H(Hx.)))
	defb 0f5h,0f2h,00eh,0d4h,028h,0b7h,028h,048h,078h,0b8h,0b8h,0b8h,0f5h,0f2h,00eh,0d4h	; 8fb8  ....(.(Hx.......
	defb 0b7h,077h,0b7h,028h,048h,068h,068h,068h,0f5h,0f2h,00fh,0d1h,00ah,0a9h,0f4h,089h	; 8fc8  .w.(Hhhh........
	defb 069h,0f4h,049h,029h,0f4h,009h,0a8h,088h,068h,048h,028h,008h,0a7h,087h,067h,0f4h	; 8fd8  i.I)....hH(...g.
	defb 047h,027h,0f4h,007h,0a6h,0f5h,0f2h,0b0h,0eeh,0c0h,0c0h,0f5h,0f2h,090h,0eeh,0c0h	; 8fe8  G'..............
	defb 0c0h,0f5h,0f2h,050h,0d1h,078h,078h,0c0h,0f0h,0fdh,08fh	; 8ff8  ...P.xx....

; ======================================================================
; CODIGO 0x9003..0x901a  (23 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== EL MOTOR DE SONIDO =====
; ----------------------------------------------------------------------
envolvente_explosion:		; PSG R11-R13 con los 3 bytes de 0x901A: la envolvente larga de la explosion de la nave
	ld hl,0901ah		;9003   ; la larga
	jr L_900B		;9006   ; sigue
envolvente_corta:		; R11-R13 con los de 0x901D
	ld hl,0901dh		;9008   ; la corta
L_900B:
	ld b,003h		;900b   ; 3 registros
	ld a,00bh		;900d   ; desde R11
L_900F:
	push af			;900f   ; guardado
	ld e,(hl)			;9010   ; el valor
	inc hl			;9011
	call 00093h		;9012   ; BIOS WRTPSG - Writes data to PSG-register | WRTPSG
	pop af			;9015   ; el registro
	inc a			;9016   ; el siguiente
	djnz L_900F		;9017   ; los 3
	ret			;9019   ; listo

; ----------------------------------------------------------------------
; DATOS envolventes: Dos envolventes [R11][R12][R13]: F8 28 00 y D4 06 00
;   0x901a..0x9020  (6 bytes)
DATA_envolventes:
	defb 0f8h,028h,000h,0d4h,006h,000h	; 901a

; ======================================================================
; CODIGO 0x9020..0x90e8  (200 bytes)
; ======================================================================


sonido:		; Cada cuadro: manda al PSG lo que dejo el cuadro anterior en 0xE180 (tono y volumen de los tres canales, y el ruido), la explosion de la nave, y repasa las 41 voces de 0xE190 (8 bytes cada una) con sus partituras de 0x9198
	ld hl,0e180h		;9020   ; por canal: R0/R1 el tono, R8 el volumen
	ld c,008h		;9023   ; R8: el volumen del canal A
	ld d,000h		;9025   ; R0: el tono del canal A
	ld b,003h		;9027   ; 3 canales
L_9029:
	ld a,d			;9029   ; el registro del tono
	ld e,(hl)			;902a   ; el byte bajo
	call 00093h		;902b   ; BIOS WRTPSG - Writes data to PSG-register
	inc l			;902e   ; +1
	inc a			;902f   ; el registro alto
	ld e,(hl)			;9030   ; el byte alto
	call 00093h		;9031   ; BIOS WRTPSG - Writes data to PSG-register
	inc l			;9034   ; +2
	inc a			;9035   ; el registro del canal siguiente
	ld d,a			;9036   ; en D
	ld a,c			;9037   ; el registro del volumen
	ld e,(hl)			;9038   ; el volumen
	call 00093h		;9039   ; BIOS WRTPSG - Writes data to PSG-register
	inc l			;903c   ; +3
	inc a			;903d   ; el siguiente
	ld c,a			;903e   ; en C
	ex af,af'			;903f   ; el bit de ruido de cada canal (bit 0 del byte de volumen, rotado a A')
	rr (hl)		;9040   ; el bit de ruido...
	rr a		;9042   ; ...a A'
	ex af,af'			;9044
	inc l			;9045   ; el canal siguiente
	djnz L_9029		;9046   ; los 3
	ex af,af'			;9048   ; R7: tonos en los tres, ruido donde toque, el puerto B de salida (bit 7)
	cpl			;9049   ; los bits de ruido al reves...
	and 0e0h		;904a   ; ...los tres...
	rrca			;904c   ; ...en los bits 3-5
	rrca			;904d
	or 080h		;904e   ; puerto B de salida
	ld e,a			;9050
	ld a,007h		;9051   ; R7
	call 00093h		;9053   ; BIOS WRTPSG - Writes data to PSG-register
	ld a,(0e198h)		;9056   ; 0xE198: la explosion de la nave; 1 = empieza (envolvente y ruido 0x0A)
	dec a			;9059   ; 1?
	jr z,L_9073		;905a   ; empieza
	dec a			;905c   ; 2?
	jr nz,L_9086		;905d   ; no: nada
	ld hl,0e18dh		;905f   ; 2: el periodo del ruido va cambiando
	ld a,(hl)			;9062   ; la cuenta
	dec (hl)			;9063   ; menos uno
	inc hl			;9064   ; el periodo del ruido
	cp 0ech		;9065   ; aun por encima de 0xEC?
	jr nc,L_906D		;9067   ; si
	dec (hl)			;9069   ; si no, el periodo...
	dec (hl)			;906a   ; ...baja de 2 en 2
	jr L_907E		;906b   ; sigue
L_906D:
	ld a,(hl)			;906d   ; el periodo...
	add a,008h		;906e   ; ...sube de 8 en 8
	ld (hl),a			;9070   ; guardado
	jr L_907E		;9071   ; sigue
L_9073:
	call envolvente_explosion		;9073   ; la envolvente larga
	ld hl,0e18dh		;9076   ; la cuenta...
	ld (hl),0ffh		;9079   ; ...0xFF
	inc hl			;907b   ; el periodo...
	ld (hl),00ah		;907c   ; ...0x0A
L_907E:
	ld e,(hl)			;907e   ; el periodo
	ld a,006h		;907f   ; R6
	call 00093h		;9081   ; BIOS WRTPSG - Writes data to PSG-register | WRTPSG
	jr L_908D		;9084   ; sigue
L_9086:
	ld a,(0e18ch)		;9086   ; 0xE18C: envolvente corta para quien la pida
	and a			;9089   ; pedida?
	call nz,envolvente_corta		;908a   ; si: la corta
L_908D:
	ld hl,0e190h		;908d   ; 0xE180-0xE18F a cero: cada cuadro los canales empiezan callados...
	ld b,001h		;9090   ; un bloque de 16
	call borra_bloques		;9092   ; a cero
	ld hl,0e190h		;9095   ; ...y las voces, de la de mas prioridad a la de menos, los van ocupando: C = canales libres (3)
	ld de,09198h		;9098   ; las partituras
	ld c,003h		;909b   ; 3 canales libres
	ld b,029h		;909d   ; 41 voces
L_909F:
	push de			;909f   ; guardados
	push hl			;90a0
	ld a,(hl)			;90a1   ; el estado
	and a			;90a2   ; en marcha?
	call nz,voz		;90a3   ; si: suena
	pop hl			;90a6   ; recupera
	ld de,00008h		;90a7   ; la voz siguiente...
	add hl,de			;90aa   ; ...8 bytes mas alla
	pop de			;90ab   ; recupera
	inc de			;90ac   ; su partitura...
	inc de			;90ad   ; ...en la tabla
	djnz L_909F		;90ae   ; las 41
	ret			;90b0   ; listo
voz:		; Una voz [+0 estado][+1 duracion][+2 cuenta][+3 volumen][+4/+5 partitura][+6/+7 vuelta]: 1 = empieza (estado 2, cuenta 0xFE, la partitura de su puntero); despues cuenta hasta la duracion y lee el siguiente byte
	dec a			;90b1
	jp nz,L_90C4		;90b2   ; ya empezada
	push hl			;90b5   ; guardado
	inc (hl)			;90b6   ; estado 2
	inc hl			;90b7   ; +1...
	inc hl			;90b8   ; ...+2
	ld (hl),0feh		;90b9   ; la cuenta, 0xFE
	inc hl			;90bb   ; +3...
	inc hl			;90bc   ; ...+4
	ld a,(de)			;90bd   ; la partitura...
	ld (hl),a			;90be   ; ...en +4...
	inc de			;90bf
	inc hl			;90c0   ; ...+5
	ld a,(de)			;90c1
	ld (hl),a			;90c2   ; en +5
	pop hl			;90c3   ; recupera
L_90C4:
	inc hl			;90c4   ; +1
	ld d,(hl)			;90c5   ; la duracion
	inc hl			;90c6   ; +2
	inc (hl)			;90c7   ; la cuenta + 1
	ld a,(hl)			;90c8
	cp d			;90c9   ; llegada?
	jp c,voz_canal		;90ca   ; no: la nota sigue
	ld (hl),000h		;90cd   ; la cuenta a 0
	inc hl			;90cf   ; +3...
	inc hl			;90d0   ; ...+4
	ld e,(hl)			;90d1   ; la partitura
	inc hl			;90d2   ; +5
	ld d,(hl)			;90d3
L_90D4:
	ld a,(de)			;90d4   ; < 0xD0: una nota
	inc de			;90d5   ; avanza
	cp 0d0h		;90d6   ; menos de 0xD0?...
	jp c,voz_nota		;90d8   ; ...una nota
	cp 0f0h		;90db   ; 0xD0-0xEF: la duracion de las notas (0x9110)
	jr c,$+51		;90dd   ; 0xD0-0xEF: la duracion
	push hl			;90df   ; 0xF0-0xF5: ordenes (tabla 0x90E8)
	ld hl,090e8h		;90e0   ; las 6 ordenes
	and 00fh		;90e3   ; 0-5
	jp despacha		;90e5   ; a la suya

; ----------------------------------------------------------------------
; DATOS ordenes_voz: 0xF0 llamar, 0xF1 volver, 0xF2 volumen, 0xF3 volumen + 1,
;   0xF4 volumen - 1, 0xF5 fin
;   0x90e8..0x90f4  (12 bytes)
DATA_ordenes_voz:
	defb 0f4h,090h,007h,091h,01bh,091h,025h,091h,02dh,091h,035h,091h	; 90e8  ......%.-.5.

; ======================================================================
; CODIGO 0x90f4..0x9198  (164 bytes)
; ======================================================================


voz_llama:		; 0xF0: salta a la direccion de los dos bytes siguientes guardando la vuelta en +6/+7 (un trozo de partitura comun)
	pop hl			;90f4   ; HL = +5
	inc hl			;90f5   ; +6
	inc de			;90f6   ; detras...
	inc de			;90f7   ; ...de los dos bytes
	ld (hl),e			;90f8   ; la vuelta...
	inc hl			;90f9   ; ...en +6...
	ld (hl),d			;90fa   ; ...+7
	dec hl			;90fb   ; +6...
	dec hl			;90fc   ; ...+5
	dec de			;90fd   ; el segundo byte
	ld a,(de)			;90fe   ; el alto
	dec de			;90ff   ; el primero
	ex af,af'			;9100   ; (a un lado)
	ld a,(de)			;9101   ; el bajo
	ld e,a			;9102   ; en E
	ex af,af'			;9103   ; el alto...
	ld d,a			;9104   ; ...en D
	jr $-49		;9105   ; a leer alli
voz_vuelve:		; 0xF1: vuelve a donde dejo 0xF0 (+6/+7)
	pop hl			;9107   ; HL = +5
	inc hl			;9108   ; +6
	ld e,(hl)			;9109   ; la vuelta
	inc hl			;910a
	ld d,(hl)			;910b
	dec hl			;910c   ; +6...
	dec hl			;910d   ; ...+5
	jr $-58		;910e   ; a leer alli
voz_duracion:		; 0xD0-0xEF: la duracion en cuadros (0-31) de las notas que siguen, en +1
	push hl			;9110   ; guardado
	dec hl			;9111   ; +5...
	dec hl			;9112
	dec hl			;9113
	dec hl			;9114   ; ...+1
	sub 0d0h		;9115   ; 0-31
	ld (hl),a			;9117   ; la duracion
	pop hl			;9118   ; recupera
	jr $-69		;9119   ; y el siguiente byte
voz_volumen:		; 0xF2: el volumen del byte siguiente en +3 (bits 0-4 el volumen o 16 = envolvente, 5-6 envolvente corta, 7 ruido)
	pop hl			;911b   ; HL = +5
	dec hl			;911c   ; +4...
	dec hl			;911d   ; ...+3
	ld a,(de)			;911e   ; el volumen
	inc de			;911f   ; avanza
	ld (hl),a			;9120   ; en +3
	inc hl			;9121   ; +4...
	inc hl			;9122   ; ...+5
	jr $-79		;9123   ; y el siguiente byte
voz_mas_fuerte:		; 0xF3: volumen + 1
	pop hl			;9125   ; HL = +5
	dec hl			;9126   ; +4...
	dec hl			;9127   ; ...+3
	inc (hl)			;9128   ; volumen + 1
	inc hl			;9129   ; +4...
	inc hl			;912a   ; ...+5
	jr $-87		;912b   ; y el siguiente byte
voz_mas_flojo:		; 0xF4: volumen - 1
	pop hl			;912d   ; HL = +5
	dec hl			;912e   ; +4...
	dec hl			;912f   ; ...+3
	dec (hl)			;9130   ; volumen - 1
	inc hl			;9131   ; +4...
	inc hl			;9132   ; ...+5
	jr $-95		;9133   ; y el siguiente byte
voz_fin:		; 0xF5: la voz se acaba
	pop hl			;9135   ; HL = +5
	ld de,0fffbh		;9136   ; - 5...
	add hl,de			;9139   ; ...+0
	ld (hl),000h		;913a   ; estado 0: acabada
	ret			;913c   ; listo
voz_nota:		; Guarda la partitura; si la nota pide envolvente (bits 5-6 del volumen), 0xE18C
	ld (hl),d			;913d   ; la partitura...
	dec hl			;913e   ; ...en +5...
	ld (hl),e			;913f   ; ...+4
	dec hl			;9140   ; +3
	ld a,(hl)			;9141   ; el volumen
	and 060h		;9142   ; bits 5-6?
	jr z,L_9149		;9144   ; no
	ld (0e18ch),a		;9146   ; si: la envolvente corta
L_9149:
	dec hl			;9149   ; +2
voz_canal:		; Si queda canal libre, la nota sonando de esta voz va a el: periodo de la tabla 0x91EA (nibble alto = nota) dividido por 2 tantas veces como el nibble bajo (la octava); 0xE_ = silencio
	dec c			;914a   ; un canal menos
	ret m			;914b   ; no quedaban: nada
	inc hl			;914c   ; +3
	ld a,(hl)			;914d   ; el volumen...
	ex af,af'			;914e   ; ...a A'
	inc hl			;914f   ; +4
	ld e,(hl)			;9150   ; la partitura
	inc hl			;9151   ; +5
	ld d,(hl)			;9152
	dec de			;9153   ; el byte de antes:...
	ld a,(de)			;9154   ; ...la nota
	and 0f0h		;9155   ; nibble alto
	cp 0e0h		;9157   ; 0xE_?
	jr z,L_9193		;9159   ; si: silencio
	ld hl,091eah		;915b   ; la tabla de periodos
	srl a		;915e   ; la nota...
	srl a		;9160   ; ...x 2
	srl a		;9162
	add a,l			;9164
	ld l,a			;9165
	jr nc,L_9169		;9166
	inc h			;9168
L_9169:
	ld a,(hl)			;9169   ; el periodo
	inc hl			;916a
	ld h,(hl)			;916b
	ld l,a			;916c
	ld a,(de)			;916d   ; la nota otra vez
	and 00fh		;916e   ; la octava
L_9170:
	srl h		;9170   ; / 2...
	rr l		;9172
	dec a			;9174   ; ...tantas veces
	jr nz,L_9170		;9175
L_9177:
	ex de,hl			;9177   ; DE = el periodo
	ld a,c			;9178   ; el canal...
	add a,a			;9179   ; ...x 4...
	add a,a			;917a
	ld hl,0e180h		;917b   ; ...+ 0xE180
	add a,l			;917e
	ld l,a			;917f
	jr nc,L_9183		;9180
	inc h			;9182
L_9183:
	ld (hl),e			;9183   ; +0
	inc hl			;9184   ; +1
	ld (hl),d			;9185   ; el periodo
	inc hl			;9186   ; +2
	ex af,af'			;9187   ; el volumen
	ld d,a			;9188   ; en D
	and 01fh		;9189   ; bits 0-4...
	ld (hl),a			;918b   ; ...al canal
	inc hl			;918c   ; +3
	xor a			;918d   ; 0
	rl d		;918e   ; el bit 7...
	rla			;9190   ; ...al bit 0:...
	ld (hl),a			;9191   ; ...el ruido
	ret			;9192   ; listo
L_9193:
	ld hl,00000h		;9193   ; periodo 0: silencio
	jr L_9177		;9196   ; sigue

; ----------------------------------------------------------------------
; DATOS partituras: Los 41 punteros a las partituras de las voces (0xE190 + 8
;   x n), de mas a menos prioridad
;   0x9198..0x91ea  (82 bytes)
DATA_partituras:
	defb 0d1h,08fh,0eeh,08fh,0f4h,08fh,0adh,08fh,0b9h,08fh,091h,08fh,09fh,08fh,0f4h,08fh	; 9198  ................
	defb 002h,092h,030h,095h,01bh,08fh,03eh,08fh,053h,08fh,082h,08fh,0a9h,093h,027h,094h	; 91a8  ..0...>.S.....'.
	defb 0c5h,08fh,014h,092h,04bh,092h,054h,095h,078h,095h,023h,092h,05ah,092h,082h,092h	; 91b8  ....K.T.x.#.Z...
	defb 0b8h,092h,0fbh,092h,03eh,093h,082h,093h,08fh,093h,09ch,093h,053h,094h,05ch,094h	; 91c8  ....>.......S.\.
	defb 002h,095h,0bah,094h,0b8h,092h,0b0h,092h,0fah,08fh,0a6h,092h,0b5h,093h,0e2h,093h	; 91d8  ................
	defb 011h,094h	; 91e8

; ----------------------------------------------------------------------
; DATOS notas: Los 12 periodos de la octava mas grave (de do a si) del PSG
;   0x91ea..0x9202  (24 bytes)
DATA_notas:
	defb 0c8h,0d5h,0c8h,0c9h,075h,0beh,0c4h,0b3h,0adh,0a9h,028h,0a0h,02ah,097h,0aeh,08eh	; 91ea  ....u.....(.*...
	defb 0ach,086h,01dh,07fh,0fbh,077h,03fh,071h	; 91fa  .....w?q

; ----------------------------------------------------------------------
; DATOS musica: Las partituras: notas [nota][octava], duraciones 0xD0-0xEF y
;   ordenes 0xF0-0xF5
;   0x9202..0x959c  (922 bytes)
DATA_musica:
	defb 0f2h,050h,0dah,097h,0b7h,008h,0b7h,097h,087h,067h,087h,097h,057h,047h,007h,097h	; 9202  .P.......g..WG..
	defb 097h,0f5h,0d5h,0f0h,038h,092h,096h,0b6h,007h,027h,007h,047h,067h,087h,0e4h,097h	; 9212  ....8....'.Gg...
	defb 0f5h,0d6h,0f0h,038h,092h,096h,007h,0b6h,027h,007h,047h,027h,057h,047h,097h,087h	; 9222  ...8....'.G'WG..
	defb 097h,0b7h,047h,067h,087h,0f5h,0f2h,050h,048h,008h,028h,0b7h,008h,097h,0b7h,087h	; 9232  ..Gg...PH.(.....
	defb 097h,047h,057h,027h,007h,0b6h,096h,086h,0f1h,0d5h,0f0h,06fh,092h,046h,056h,066h	; 9242  .GW'.......o.FVf
	defb 086h,096h,0b6h,007h,027h,0e4h,047h,0f5h,0d6h,0f0h,06fh,092h,046h,086h,066h,096h	; 9252  ....'.G...o.F.f.
	defb 086h,007h,0b6h,027h,007h,047h,027h,057h,047h,027h,007h,0b6h,0f5h,0f2h,00dh,008h	; 9262  ...'.G'WG'......
	defb 097h,0b7h,087h,097h,067h,087h,047h,057h,007h,027h,0b6h,096h,086h,066h,046h,0f1h	; 9272  ....g.GW.'...fF.
	defb 0d6h,0f2h,00dh,095h,095h,046h,046h,096h,096h,096h,046h,026h,006h,0b5h,095h,095h	; 9282  .....FF...F&....
	defb 0b5h,0b5h,0b5h,006h,006h,026h,026h,046h,046h,056h,056h,046h,046h,026h,006h,0b5h	; 9292  .....&&FFVVFF&..
	defb 085h,095h,0b5h,0f5h,0f2h,00bh,0d6h,0c0h,0c0h,0c0h,0c0h,0f0h,0bbh,092h,0f2h,00dh	; 92a2  ................
	defb 0d6h,0c0h,0c0h,0f0h,0bbh,092h,0f2h,00fh,0d6h,077h,077h,077h,008h,028h,028h,028h	; 92b2  .........www.(((
	defb 058h,048h,048h,048h,008h,028h,028h,028h,098h,078h,078h,078h,008h,028h,028h,028h	; 92c2  XHHH.(((.xxx.(((
	defb 058h,048h,048h,048h,008h,078h,078h,078h,0b8h,009h,009h,009h,0a8h,088h,088h,088h	; 92d2  XHHH.xxx........
	defb 078h,058h,058h,058h,038h,028h,028h,028h,0a7h,0a8h,0a8h,0a8h,009h,0a8h,0a8h,0a8h	; 92e2  xXXX8(((........
	defb 078h,0d8h,098h,058h,028h,078h,048h,028h,0f5h,0f2h,00dh,0d6h,048h,048h,048h,077h	; 92f2  x..X(xH(....HHHw
	defb 028h,028h,028h,097h,008h,008h,008h,077h,097h,097h,097h,0b7h,048h,048h,048h,077h	; 9302  (((....w....HHHw
	defb 028h,028h,028h,097h,008h,008h,008h,077h,028h,028h,028h,078h,088h,088h,088h,078h	; 9312  (((....w(((x...x
	defb 058h,058h,058h,038h,028h,028h,028h,008h,0a7h,0a7h,0a7h,028h,038h,038h,038h,058h	; 9322  XXX8(((....(888X
	defb 038h,038h,038h,008h,0d8h,058h,028h,097h,028h,0b7h,097h,0f5h,0f2h,00dh,0d6h,077h	; 9332  888..X(.(......w
	defb 077h,077h,077h,097h,097h,097h,008h,0b7h,0b7h,0b7h,0b7h,077h,077h,077h,077h,008h	; 9342  www........wwww.
	defb 008h,008h,008h,028h,028h,028h,058h,048h,048h,048h,048h,028h,028h,028h,028h,038h	; 9352  ...(((XHHHH((((8
	defb 038h,038h,038h,028h,028h,028h,008h,0a7h,0a7h,0a7h,0a7h,038h,038h,038h,038h,0a8h	; 9362  888(((.....8888.
	defb 0a8h,0a8h,0a8h,078h,078h,078h,038h,028h,028h,028h,028h,078h,078h,078h,048h,0f5h	; 9372  ...xxx8((((xxxH.
	defb 0f2h,00dh,0d7h,028h,028h,0c0h,028h,038h,058h,078h,078h,078h,0f5h,0f2h,00dh,0d7h	; 9382  ...((.(8Xxxx....
	defb 097h,097h,0c0h,097h,0a7h,008h,028h,028h,028h,0f5h,0f2h,00dh,0d7h,067h,067h,0c0h	; 9392  ......(((....gg.
	defb 067h,077h,097h,0b7h,0b7h,0b7h,0f5h,0f2h,00fh,0d4h,077h,097h,077h,097h,008h,028h	; 93a2  gw........w.w..(
	defb 008h,028h,0f5h,0e8h,0f2h,050h,0b7h,077h,047h,007h,0e2h,0c0h,0d6h,0b7h,0e2h,077h	; 93b2  .(...P.wG......w
	defb 0d6h,047h,0d8h,007h,047h,077h,037h,067h,097h,0e8h,057h,097h,008h,028h,0e2h,0c0h	; 93c2  .G..Gw7g..W..(..
	defb 0d6h,038h,0e2h,008h,0d6h,087h,0d8h,057h,037h,007h,087h,037h,008h,0f0h,0b5h,093h	; 93d2  .8.....W7..7....
	defb 0e8h,0f2h,010h,077h,047h,007h,0b6h,0d6h,0c0h,0c0h,0c0h,076h,047h,047h,047h,007h	; 93e2  ...wG......vGGG.
	defb 0d8h,0b6h,007h,047h,007h,037h,057h,0e8h,027h,057h,097h,008h,0d6h,0c0h,0c0h,0c0h	; 93f2  ...G.7W.'W......
	defb 008h,087h,087h,087h,057h,0d8h,037h,007h,086h,057h,037h,086h,0f0h,0e2h,093h,0f2h	; 9402  ....W.7..W7.....
	defb 00dh,0e8h,0b7h,0b7h,0b7h,0b7h,0b7h,0b7h,077h,0b7h,097h,097h,097h,097h,087h,087h	; 9412  ........w.......
	defb 008h,028h,0f0h,011h,094h,0f2h,00eh,0d3h,00ah,0b9h,0a9h,099h,089h,079h,069h,059h	; 9422  .(...........yiY
	defb 049h,039h,029h,019h,009h,0b8h,0a8h,098h,088h,078h,068h,058h,048h,038h,028h,018h	; 9432  I9)......xhXH8(.
	defb 008h,0b7h,0a7h,097h,087h,077h,067h,057h,047h,037h,027h,017h,007h,0b6h,0a6h,096h	; 9442  .....wgWG7'.....
	defb 0f5h,0f2h,00fh,0d1h,0b8h,0c0h,078h,0c0h,098h,0f5h,0d5h,0f2h,04fh,048h,048h,0f3h	; 9452  ......x.....OHH.
	defb 048h,048h,0f4h,048h,0f3h,048h,0f4h,028h,028h,028h,0f3h,028h,0f4h,028h,028h,028h	; 9462  HH.H.H.(((.(.(((
	defb 0f3h,028h,0f4h,028h,0f3h,028h,0d5h,0f4h,058h,058h,0f3h,058h,058h,0f4h,058h,0f3h	; 9472  .(.(.(..XX.XX.X.
	defb 058h,0f4h,048h,048h,048h,0f3h,048h,0f4h,048h,048h,048h,0f3h,048h,0f4h,048h,0f3h	; 9482  X.HHH.H.HHH.H.H.
	defb 048h,058h,058h,0c0h,058h,0f4h,058h,0f3h,058h,078h,078h,0c0h,078h,0f4h,078h,0f3h	; 9492  HXX.X.X.Xxx.x.x.
	defb 078h,0f4h,078h,0f3h,078h,0f4h,078h,0f3h,078h,098h,098h,0c0h,098h,0f4h,098h,0f3h	; 94a2  x.x.x.x.x.......
	defb 098h,0f4h,098h,0f3h,098h,0f0h,027h,094h,0f2h,00eh,0d5h,007h,047h,077h,008h,007h	; 94b2  ......'.....Gw..
	defb 047h,077h,008h,007h,047h,077h,008h,007h,047h,077h,008h,007h,047h,077h,008h,007h	; 94c2  Gw..Gw..Gw..Gw..
	defb 047h,077h,008h,007h,047h,077h,008h,007h,047h,077h,008h,0f2h,010h,018h,018h,0c0h	; 94d2  Gw..Gw..Gw......
	defb 018h,0f4h,018h,0f3h,018h,038h,038h,0c0h,038h,0f4h,038h,0f3h,038h,0f4h,038h,0f3h	; 94e2  .....88.8.8.8.8.
	defb 038h,0f4h,038h,0f3h,038h,0f2h,00dh,057h,097h,008h,058h,058h,008h,097h,057h,0f5h	; 94f2  8.8.8..W..XX..W.
	defb 0f2h,00dh,0e4h,007h,076h,007h,076h,007h,076h,007h,076h,0d5h,0f2h,010h,086h,086h	; 9502  ....v.v.v.v.....
	defb 0c0h,086h,0f4h,086h,0f3h,086h,0a6h,0a6h,0c0h,0a6h,0f4h,0a6h,0f3h,0a6h,0f4h,0a6h	; 9512  ................
	defb 0f3h,0a6h,0f4h,0a6h,0f3h,0a6h,0f2h,00fh,0dah,058h,058h,008h,057h,0f5h,0f2h,050h	; 9522  .........XX.W..P
	defb 0d6h,048h,018h,028h,0b7h,008h,097h,0b7h,087h,097h,047h,067h,027h,017h,0b6h,096h	; 9532  .H.(......Gg'...
	defb 086h,096h,017h,0b6h,027h,017h,047h,027h,067h,047h,097h,087h,097h,0b7h,047h,067h	; 9542  ....'.G'gG....Gg
	defb 087h,0f5h,0f2h,00dh,0d6h,018h,097h,0b7h,087h,097h,067h,087h,047h,067h,017h,027h	; 9552  ..........g.Gg.'
	defb 0b6h,096h,086h,066h,046h,046h,096h,086h,0b6h,096h,017h,0b6h,027h,017h,047h,027h	; 9562  ...fFF......'.G'
	defb 067h,047h,027h,017h,0b6h,0f5h,0f2h,00dh,0d6h,095h,095h,046h,046h,096h,096h,096h	; 9572  gG'........FF...
	defb 046h,026h,016h,0b5h,095h,095h,0b5h,0b5h,0b5h,016h,016h,026h,026h,046h,046h,066h	; 9582  F&.........&&FFf
	defb 066h,046h,046h,026h,016h,0b5h,085h,095h,0b5h,0f5h	; 9592  fFF&......

; ======================================================================
; CODIGO 0x959c..0x95ed  (81 bytes)
; ======================================================================



; ----------------------------------------------------------------------
; ===== LOS GRAFICOS: SE MONTAN AL ENCENDER =====
; ----------------------------------------------------------------------
monta_graficos:		; Lee el guion de 0x980C y monta en la RAM los dibujos de sprites y caracteres: copia bloques de 8 bytes, salta, y los gira o los refleja con las ordenes de 0x95FD; al acabar, los colores (0x98AE)
	ld iy,0980ch		;959c   ; el guion
L_95A0:
	ld a,(iy+000h)		;95a0   ; el byte
	inc iy		;95a3   ; avanza
	and a			;95a5   ; 0:...
	jp z,colores		;95a6   ; ...fin: los colores
	ld b,a			;95a9   ; bit 7: una orden (0-12)
	and 03fh		;95aa   ; el numero (0-63)
	bit 7,b		;95ac   ; bit 7?
	jr z,L_95B8		;95ae   ; no
	ld hl,095fdh		;95b0   ; las ordenes
	call despacha		;95b3   ; la suya
	jr L_95A0		;95b6   ; el siguiente byte
L_95B8:
	bit 6,b		;95b8   ; bit 6: copiar N x 8 bytes del origen (IX) al destino (DE)
	jr z,L_95C1		;95ba   ; no
	call copia_bloques		;95bc   ; N bloques copiados
	jr L_95A0		;95bf   ; el siguiente byte
L_95C1:
	call salta_bloques		;95c1   ; si no, saltar N x 8 bytes del destino
	jr L_95A0		;95c4   ; el siguiente byte
enemigo_desafio:		; Los dibujos del enemigo de un desafio (A = 0-7, tabla 0x95ED): su color a 0xE05C y sus sprites montados en 0xF000 y subidos a 0x3C00
	add a,a			;95c6   ; x 2
	ld hl,095edh		;95c7   ; la tabla
	add a,l			;95ca
	ld l,a			;95cb
	jr nc,L_95CF		;95cc
	inc h			;95ce
L_95CF:
	ld a,(hl)			;95cf   ; el juego
	inc hl			;95d0
	ld h,(hl)			;95d1
	ld l,a			;95d2
	ld a,(hl)			;95d3   ; el color...
	ld (0e05ch),a		;95d4   ; ...en 0xE05C
	inc hl			;95d7   ; el guion de sus dibujos...
	push hl			;95d8
	pop ix		;95d9   ; ...en IX
	ld de,0f000h		;95db   ; montado en 0xF000
	call monta_enemigo		;95de   ; el enemigo girado
	ld de,03c00h		;95e1   ; a la VRAM 0x3C00
	ld hl,0f000h		;95e4
	ld bc,00100h		;95e7   ; 256 bytes
	jp 0005ch		;95ea   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM

; ----------------------------------------------------------------------
; DATOS dibujos_desafio: Los 8 juegos de dibujos de los enemigos de los
;   desafios: [color][guion]
;   0x95ed..0x95fd  (16 bytes)
DATA_dibujos_desafio:
	defb 04dh,09eh,08fh,09eh,0c0h,09eh,0f1h,09eh,022h,09fh,064h,09dh,023h,09dh,053h,09fh	; 95ed  M.......".d.#.S.

; ----------------------------------------------------------------------
; DATOS ordenes_graficos: Las 13 ordenes del guion de graficos (0x95A9): 0
;   enemigo girado, 1-5 giros y espejos, 6-7 copias, 8 origen, 9 destino, 10 a
;   la VRAM, 11 limpiar, 12 corridos
;   0x95fd..0x9617  (26 bytes)
DATA_ordenes_graficos:
	defb 033h,096h,080h,096h,0b7h,096h,0c3h,096h,0f0h,096h,0d9h,096h,032h,097h,046h,097h	; 95fd  3...........2.F.
	defb 05eh,097h,065h,097h,075h,097h,084h,097h,006h,097h	; 960d  ^.e.u.....

; ======================================================================
; CODIGO 0x9617..0x97ec  (469 bytes)
; ======================================================================


copia_bloques:		; Copia A x 8 bytes de IX a DE y avanza IX
	ld b,000h		;9617   ; BC =...
	add a,a			;9619   ; ...A x 8
	add a,a			;961a
	add a,a			;961b
	rl b		;961c
	ld c,a			;961e   ; en BC
	push ix		;961f   ; desde IX
	pop hl			;9621
	ldir		;9622   ; copiados
	push hl			;9624   ; IX...
	pop ix		;9625   ; ...avanza
	ret			;9627   ; listo
salta_bloques:		; DE + A x 8
	ld h,000h		;9628   ; HL =...
	add a,a			;962a   ; ...A x 8
	add a,a			;962b
	add a,a			;962c
	rl h		;962d
	ld l,a			;962f   ; en HL
	add hl,de			;9630   ; + DE
	ex de,hl			;9631   ; en DE
	ret			;9632   ; listo
monta_enemigo:		; Orden 0: un enemigo de 16 x 16 girado en sus posturas: el cuarto que da el guion y los demas sacados de el girando 90 grados (0x96A4) y reflejando (0x96F5)
	ld a,002h		;9633   ; dos bloques
	call copia_bloques		;9635   ; copiados
	ld a,(ix+000h)		;9638   ; el siguiente byte
	inc a			;963b   ; 0xFF?
	jr nz,L_9647		;963c   ; no
	inc ix		;963e   ; si: se salta
	ld a,006h		;9640   ; seis bloques
	call copia_bloques		;9642   ; copiados
	jr L_964F		;9645   ; sigue
L_9647:
	call orden_5		;9647   ; dos reflejados
	ld a,004h		;964a   ; cuatro bloques
	call copia_bloques		;964c   ; copiados
L_964F:
	ld a,(ix+000h)		;964f   ; el siguiente byte
	inc a			;9652   ; 0xFF?
	jr nz,L_965E		;9653   ; no: girar
	ld hl,0f000h		;9655   ; si: lo de 0xF000...
	ld bc,000c0h		;9658   ; ...192 bytes...
	ldir		;965b   ; ...copiado detras
	ret			;965d   ; listo
L_965E:
	call L_9664		;965e   ; cuatro veces...
	call L_9664		;9661
L_9664:
	call L_9667		;9664   ; ...los cuatro bloques girados
L_9667:
	ld hl,0ffc8h		;9667   ; el de 0x38 atras
	call gira_90		;966a   ; girado
	ld hl,0ffd0h		;966d   ; el de 0x30 atras
	call gira_90		;9670   ; girado
	ld hl,0ffb0h		;9673   ; el de 0x50 atras
	call gira_90		;9676   ; girado
	ld hl,0ffb8h		;9679   ; el de 0x48 atras
	call gira_90		;967c   ; girado
	ret			;967f   ; listo
orden_1:		; Orden 1: un bloque y sus tres giros alrededor
	ld a,001h		;9680   ; un bloque
	call copia_bloques		;9682   ; copiado
	ld hl,00008h		;9685   ; + 8
	add hl,de			;9688   ; detras
	push de			;9689   ; guardado
	ex de,hl			;968a   ; en DE
	ld hl,0fff0h		;968b   ; el de 0x10 atras
	call gira_90		;968e   ; girado
	ld hl,0fff8h		;9691   ; el de 8 atras
	call gira_90		;9694   ; girado
	pop de			;9697   ; recupera
	ld hl,00010h		;9698   ; el de 0x10 adelante
	call gira_90		;969b   ; girado
	ld hl,00010h		;969e   ; + 0x10
	add hl,de			;96a1
	ex de,hl			;96a2   ; en DE
	ret			;96a3   ; listo
gira_90:		; Gira 90 grados el bloque de 8 x 8 de HL + DE y lo deja en DE
	add hl,de			;96a4   ; el bloque de origen
	ld c,008h		;96a5   ; 8 columnas
L_96A7:
	ld b,008h		;96a7   ; 8 filas
	push hl			;96a9   ; guardado
L_96AA:
	rlc (hl)		;96aa   ; el bit de la izquierda...
	rra			;96ac   ; ...a A
	inc hl			;96ad   ; la fila siguiente
	djnz L_96AA		;96ae   ; las 8
	pop hl			;96b0   ; recupera
	ld (de),a			;96b1   ; la columna, en fila
	inc de			;96b2   ; la siguiente
	dec c			;96b3   ; las 8
	jr nz,L_96A7		;96b4
	ret			;96b6   ; listo
orden_2:		; Orden 2: refleja en espejo los tres bloques de atras
	ld a,001h		;96b7   ; un bloque...
	call salta_bloques		;96b9   ; ...saltado
	ld a,002h		;96bc   ; dos bloques
	call copia_bloques		;96be   ; copiados
	jr L_96C8		;96c1   ; sigue
orden_3:		; Orden 3: copia 3 y los refleja
	ld a,003h		;96c3   ; tres bloques
	call copia_bloques		;96c5   ; copiados
L_96C8:
	ld hl,0fff8h		;96c8   ; el de 8 atras
	call refleja		;96cb   ; reflejado
	ld hl,0ffe8h		;96ce   ; el de 0x18 atras
	call refleja		;96d1   ; reflejado
	ld hl,0ffd8h		;96d4   ; el de 0x28 atras
	jr refleja		;96d7   ; reflejado
orden_5:		; Orden 5: refleja a izquierda-derecha dos bloques
	ld hl,0fff0h		;96d9   ; el de 0x10 atras
	push hl			;96dc   ; guardado
	call L_96E1		;96dd   ; reflejado y corrido
	pop hl			;96e0   ; otra vez
L_96E1:
	call refleja		;96e1   ; reflejado
	ld hl,0fff8h		;96e4   ; el que acaba de dejar
	add hl,de			;96e7
	ld b,008h		;96e8   ; 8 filas
L_96EA:
	sla (hl)		;96ea   ; un pixel a la izquierda
	inc hl			;96ec   ; la siguiente
	djnz L_96EA		;96ed   ; las 8
	ret			;96ef   ; listo
orden_4:		; Orden 4: desplaza un bloque un pixel a la izquierda
	ld hl,0fff8h		;96f0   ; el de 8 atras
	jr L_96E1		;96f3   ; sigue
refleja:		; Refleja de izquierda a derecha el bloque de 8 x 8 de HL + DE en DE
	add hl,de			;96f5   ; el bloque de origen
	ld c,008h		;96f6   ; 8 filas
L_96F8:
	ld b,008h		;96f8   ; 8 bits
L_96FA:
	rlc (hl)		;96fa   ; el de la izquierda...
	rra			;96fc   ; ...entra por la izquierda de A
	djnz L_96FA		;96fd   ; los 8
	ld (de),a			;96ff   ; la fila al reves
	inc hl			;9700   ; la siguiente
	inc de			;9701
	dec c			;9702   ; las 8
	jr nz,L_96F8		;9703
	ret			;9705   ; listo
orden_12:		; Orden 12: 7 copias de 48 bytes, cada una corrida un pixel a la derecha: los dibujos de la formacion vienen corridos de fabrica para pintarlos en cualquier columna (0x4813)
	call L_9712		;9706   ; siete veces...
	call L_970F		;9709
	call L_970F		;970c
L_970F:
	call L_9712		;970f
L_9712:
	push de			;9712   ; guardado
	ld hl,0ffd0h		;9713   ; los 48 de atras
	add hl,de			;9716
	ld bc,00030h		;9717   ; 48 bytes
	ldir		;971a   ; copiados
	pop hl			;971c   ; la copia
	ld c,006h		;971d   ; 6 columnas
	xor a			;971f   ; (el que sale de la anterior)
	ex af,af'			;9720
	xor a			;9721
L_9722:
	ld b,008h		;9722   ; 8 filas
	ex af,af'			;9724   ; el bit que entra
L_9725:
	rr a		;9725   ; a la izquierda
	rr (hl)		;9727   ; un pixel a la derecha
	inc hl			;9729   ; la fila siguiente
	djnz L_9725		;972a   ; las 8
	rr a		;972c   ; el que sale
	dec c			;972e   ; la columna siguiente
	jr nz,L_9722		;972f   ; las 6
	ret			;9731   ; listo
orden_6:		; Orden 6: copia, salta, copia, salta
	ld a,001h		;9732   ; uno...
	call copia_bloques		;9734   ; ...copiado
	ld a,001h		;9737   ; uno...
	call salta_bloques		;9739   ; ...saltado
	ld a,001h		;973c   ; uno...
	call copia_bloques		;973e   ; ...copiado
	ld a,001h		;9741   ; uno...
	jp salta_bloques		;9743   ; ...saltado
orden_7:		; Orden 7: copia, salta, repite el bloque de 32 atras y salta
	ld a,001h		;9746   ; uno...
	call copia_bloques		;9748   ; ...copiado
	ld a,001h		;974b   ; uno...
	call salta_bloques		;974d   ; ...saltado
	ld hl,0ffe0h		;9750   ; el de 0x20 atras
	add hl,de			;9753
	ld bc,00008h		;9754   ; 8 bytes
	ldir		;9757   ; copiados
	ld a,001h		;9759   ; uno...
	jp salta_bloques		;975b   ; ...saltado
orden_8:		; Orden 8: el origen (IX) pasa a la direccion de los dos bytes siguientes del guion
	call L_976A		;975e   ; la direccion
	push hl			;9761   ; en IX
	pop ix		;9762
	ret			;9764   ; listo
orden_9:		; Orden 9: el destino (DE) pasa a la direccion de los dos bytes siguientes
	call L_976A		;9765   ; la direccion
	ex de,hl			;9768   ; en DE
	ret			;9769   ; listo
L_976A:
	ld l,(iy+000h)		;976a   ; el byte bajo...
	inc iy		;976d   ; ...avanza...
	ld h,(iy+000h)		;976f   ; ...el alto...
	inc iy		;9772   ; ...avanza
	ret			;9774   ; listo
orden_10:		; Orden 10: sube a la VRAM los 2 KB de 0xE800 a la direccion de los dos bytes siguientes
	push de			;9775   ; guardado
	call orden_9		;9776   ; DE = la VRAM
	ld hl,0e800h		;9779   ; desde 0xE800
	ld bc,00800h		;977c   ; 2 KB
	call 0005ch		;977f   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM
	pop de			;9782   ; recupera
	ret			;9783   ; listo
orden_11:		; Orden 11: 0xE800-0xF300 a cero y el destino a 0xE800
	ld hl,0f300h		;9784   ; hasta 0xF300...
	ld b,0b0h		;9787   ; ...0xB0 bloques...
	call borra_bloques		;9789   ; ...a cero
	ld de,0e800h		;978c   ; el destino
	ret			;978f   ; listo
letras_titulo:		; Las letras grandes del titulo: 3 juegos de 4 caracteres de 0x97EC, cada bit en 4 pixeles (un byte de 2 bits da una fila de 8), a la VRAM 0x0500; y los colores del titulo a 0x1C00
	ld ix,097ech		;9790   ; los tres trozos
	ld de,0f000h		;9794   ; montados en 0xF000
	ld b,003h		;9797   ; 3
L_9799:
	push bc			;9799   ; guardado
	ld l,(ix+000h)		;979a   ; el trozo
	inc ix		;979d
	ld h,(ix+000h)		;979f
	inc ix		;97a2
	call letras_amplia		;97a4   ; ensanchado
	pop bc			;97a7   ; recupera
	djnz L_9799		;97a8   ; los 3
	ld de,00500h		;97aa   ; a la VRAM 0x0500
	ld hl,0f000h		;97ad   ; desde 0xF000
	ld bc,00180h		;97b0   ; 384 bytes
	call 0005ch		;97b3   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM
	ld de,01c00h		;97b6   ; a 0x1C00
	ld hl,097f2h		;97b9   ; los colores del titulo
	ld bc,0001ah		;97bc   ; 26 bytes
	jp 0005ch		;97bf   ; BIOS LDIRVM - Block transfers to VRAM from memory | LDIRVM
letras_amplia:		; 4 caracteres: cada par de bytes se ensancha a 8 filas de 4 bytes iguales
	ld b,004h		;97c2   ; 4 caracteres
L_97C4:
	push bc			;97c4   ; guardado
	ld b,(hl)			;97c5   ; un par de bytes
	inc hl			;97c6
	ld c,(hl)			;97c7
	inc hl			;97c8
	ld a,008h		;97c9   ; 8 filas
L_97CB:
	ex af,af'			;97cb   ; la cuenta, a un lado
	ld a,b			;97cc   ; se cruzan...
	ld b,c			;97cd
	ld c,a			;97ce   ; ...B y C
	xor a			;97cf   ; la fila, vacia
	rl c		;97d0   ; un bit...
	jr nc,L_97D6		;97d2   ; ...a 0
	or 0f0h		;97d4   ; a 1: la mitad izquierda
L_97D6:
	rl c		;97d6   ; el siguiente...
	jr nc,L_97DC		;97d8   ; ...a 0
	or 00fh		;97da   ; a 1: la derecha
L_97DC:
	ld (de),a			;97dc   ; la fila...
	inc de			;97dd
	ld (de),a			;97de   ; ...cuatro veces
	inc de			;97df
	ld (de),a			;97e0
	inc de			;97e1
	ld (de),a			;97e2
	inc de			;97e3
	ex af,af'			;97e4   ; la cuenta
	dec a			;97e5   ; menos una
	jr nz,L_97CB		;97e6   ; las 8
	pop bc			;97e8   ; recupera
	djnz L_97C4		;97e9   ; los 4
	ret			;97eb   ; listo

; ----------------------------------------------------------------------
; DATOS letras_punteros: Los 3 trozos de las letras grandes: 0x9A53, 0x9A23,
;   0x9A7B
;   0x97ec..0x97f2  (6 bytes)
DATA_letras_punteros:
	defb 053h,09ah,023h,09ah,07bh,09ah	; 97ec

; ----------------------------------------------------------------------
; DATOS colores_titulo: Los 26 colores de SCREEN 1 del titulo (uno por cada 8
;   caracteres)
;   0x97f2..0x980c  (26 bytes)
DATA_colores_titulo:
	defb 060h,060h,060h,060h,060h,060h,0f0h,0f0h,0f0h,0f0h,0f0h,0f0h,070h,070h,070h,070h	; 97f2  ``````......pppp
	defb 070h,070h,0c0h,040h,040h,040h,040h,040h,040h,040h	; 9802  pp.@@@@@@@

; ----------------------------------------------------------------------
; DATOS guion_graficos: El guion de los graficos (141 ordenes): bit 7 orden,
;   bit 6 copiar, si no saltar; 0 = fin
;   0x980c..0x98ae  (162 bytes)
DATA_guion_graficos:
	defb 08bh,088h,01bh,09ah,060h,008h,088h,07bh,099h,054h,004h,060h,088h,0bbh,099h,04ch	; 980c  ....`..{.T.`...L
	defb 004h,060h,088h,0d3h,09ch,042h,085h,042h,085h,088h,0d3h,09ch,042h,085h,042h,085h	; 981c  .`...B.B....B.B.
	defb 08ah,000h,000h,089h,080h,0ech,088h,01bh,09bh,041h,084h,041h,084h,004h,083h,08ah	; 982c  .........A.A....
	defb 000h,008h,089h,080h,0ech,083h,083h,083h,083h,083h,083h,045h,084h,041h,084h,041h	; 983c  ...........E.A.A
	defb 084h,041h,084h,045h,084h,041h,084h,081h,081h,081h,081h,081h,081h,081h,081h,081h	; 984c  .A.E.A..........
	defb 081h,081h,081h,08ah,000h,010h,08bh,088h,0a3h,09ch,080h,088h,0e3h,09ch,080h,088h	; 985c  ................
	defb 024h,09dh,080h,088h,065h,09dh,080h,020h,081h,081h,081h,081h,080h,044h,086h,087h	; 986c  $...e.. .....D..
	defb 087h,087h,087h,086h,087h,08ah,000h,038h,08bh,089h,000h,0e9h,088h,024h,09dh,042h	; 987c  .......8.....$.B
	defb 085h,002h,08ch,089h,080h,0eah,088h,013h,09dh,042h,085h,002h,08ch,089h,000h,0ech	; 988c  .........B......
	defb 088h,065h,09dh,042h,085h,002h,08ch,089h,080h,0edh,088h,054h,09dh,042h,085h,002h	; 989c  .e.B.......T.B..
	defb 08ch,000h	; 98ac

; ======================================================================
; CODIGO 0x98ae..0x98e6  (56 bytes)
; ======================================================================


colores:		; La tabla de colores de SCREEN 2 (0x2000) a tramos desde el guion de 0x98E6: bit 7 = tramo largo ((bits 4-6) + 1) x 64 bytes; si no, (bits 4-6) + 1 bytes; el color en los 4 bits bajos (como tinta)
	ld de,098e6h		;98ae   ; el guion
	ld hl,02000h		;98b1   ; la tabla de colores
L_98B4:
	ld a,(de)			;98b4   ; el tramo
	inc de			;98b5   ; avanza
	and a			;98b6   ; 0:...
	ret z			;98b7   ; ...fin
	ld b,a			;98b8   ; en B
	bit 7,a		;98b9   ; largo?
	jr z,L_98CD		;98bb   ; no
	and 070h		;98bd   ; bits 4-6...
	add a,010h		;98bf   ; ...+ 1...
	push hl			;98c1   ; (guardado)
	ld l,a			;98c2   ; ...x 16...
	ld h,000h		;98c3
	ld a,b			;98c5   ; el byte
	add hl,hl			;98c6   ; ...x 4: x 64
	add hl,hl			;98c7
	ld b,h			;98c8   ; en BC
	ld c,l			;98c9
	pop hl			;98ca   ; recupera
	jr L_98D8		;98cb   ; sigue
L_98CD:
	and 070h		;98cd   ; bits 4-6...
	rrca			;98cf   ; ...abajo...
	rrca			;98d0
	rrca			;98d1
	rrca			;98d2
	inc a			;98d3   ; ...+ 1
	ld c,a			;98d4   ; en C
	ld a,b			;98d5   ; el byte
	ld b,000h		;98d6   ; B = 0
L_98D8:
	and 00fh		;98d8   ; el color...
	rlca			;98da   ; ...como tinta
	rlca			;98db
	rlca			;98dc
	rlca			;98dd
	push bc			;98de   ; guardado
	call 00056h		;98df   ; BIOS FILVRM - Fills VRAM with value | FILVRM
	pop bc			;98e2   ; recupera
	add hl,bc			;98e3   ; el tramo siguiente
	jr L_98B4		;98e4   ; sigue

; ----------------------------------------------------------------------
; DATOS guion_colores: 148 tramos de la tabla de colores y el 0 que la cierra
;   0x98e6..0x997b  (149 bytes)
DATA_guion_colores:
	defb 0d6h,0dfh,0d7h,084h,08ch,0d9h,0d9h,0bah,096h,0dfh,0d7h,08fh,076h,057h,066h,027h	; 98e6  ............vWf'
	defb 046h,027h,057h,016h,076h,076h,076h,0d5h,0d5h,0bah,096h,0dfh,0dah,07fh,034h,017h	; 98f6  F'W.vvv.......4.
	defb 036h,024h,027h,016h,024h,027h,034h,017h,016h,07fh,076h,006h,024h,027h,036h,024h	; 9906  6$'.$'4...v.$'6$
	defb 017h,026h,024h,017h,006h,024h,027h,006h,07fh,024h,027h,026h,024h,027h,036h,024h	; 9916  .&$..$'..$'&$'6$
	defb 017h,026h,024h,017h,006h,024h,027h,006h,024h,027h,016h,024h,017h,036h,024h,027h	; 9926  .&$..$'.$'.$.6$'
	defb 036h,024h,017h,026h,024h,017h,006h,024h,027h,006h,024h,017h,026h,024h,017h,036h	; 9936  6$.&$..$'.$.&$.6
	defb 024h,027h,036h,024h,017h,026h,024h,017h,006h,024h,027h,006h,024h,027h,016h,024h	; 9946  $'6$.&$..$'.$'.$
	defb 047h,006h,024h,037h,026h,024h,017h,026h,024h,017h,016h,014h,037h,024h,047h,07bh	; 9956  G.$7&$.&$...7$G{
	defb 07bh,079h,079h,074h,074h,074h,074h,07dh,07dh,07dh,07dh,07ah,07ah,07ah,07ah,07ch	; 9966  {yytttt}}}}zzzz|
	defb 07ch,07ch,07ch,0efh,000h	; 9976

; ----------------------------------------------------------------------
; DATOS dibujos: Los dibujos que monta el guion de 0x980C: la fuente, el
;   logotipo, la nave, los enemigos (un cuarto de cada uno; el resto sale
;   girando y reflejando), explosiones, disparos y carteles de puntos
;   0x997b..0x9d23  (936 bytes)
DATA_dibujos:
	defb 03fh,03fh,030h,030h,030h,030h,030h,030h,08fh,0cfh,0c0h,0cfh,0dfh,0d8h,0dfh,0cfh	; 997b  ??000000........
	defb 0cfh,0efh,06ch,0ech,0ech,06ch,0ech,0ech,0f8h,0fdh,0cdh,0cdh,0cdh,0cdh,0cdh,0cch	; 998b  ..l..l..........
	defb 0feh,0feh,080h,080h,080h,080h,0feh,0feh,07eh,0ffh,0c3h,0c3h,0c3h,0c3h,0ffh,07eh	; 999b  ........~......~
	defb 07fh,07fh,00ch,00ch,00ch,00ch,00ch,00ch,080h,080h,000h,000h,000h,000h,000h,000h	; 99ab  ................
	defb 01ch,026h,063h,063h,063h,032h,01ch,000h,00ch,01ch,00ch,00ch,00ch,00ch,03fh,000h	; 99bb  .&ccc2........?.
	defb 03eh,063h,007h,01eh,03ch,070h,07fh,000h,03fh,006h,00ch,01eh,003h,063h,03eh,000h	; 99cb  >c..<p..?....c>.
	defb 00eh,01eh,036h,066h,07fh,006h,006h,000h,07eh,060h,07eh,003h,003h,063h,03eh,000h	; 99db  ..6f....~`~..c>.
	defb 01ch,030h,060h,07eh,061h,061h,03eh,000h,07fh,063h,006h,00ch,018h,018h,018h,000h	; 99eb  .0`~aa>..c......
	defb 03ch,062h,072h,03ch,04fh,043h,03eh,000h,03eh,063h,063h,03fh,003h,006h,03ch,000h	; 99fb  <br<OC>.>cc?..<.
	defb 060h,078h,07eh,078h,060h,060h,060h,000h,021h,052h,024h,008h,012h,025h,042h,000h	; 9a0b  `x~x```.!R$..%B.
	defb 000h,000h,000h,000h,000h,000h,000h,000h,01ch,036h,063h,063h,07fh,063h,063h,000h	; 9a1b  .........6cc.cc.
	defb 07eh,063h,063h,07eh,063h,063h,07eh,000h,01eh,033h,060h,060h,060h,033h,01eh,000h	; 9a2b  ~cc~cc~..3```3..
	defb 07ch,066h,063h,063h,063h,066h,07ch,000h,03fh,030h,030h,03eh,030h,030h,03fh,000h	; 9a3b  |fcccf|.?00>00?.
	defb 07fh,060h,060h,07eh,060h,060h,060h,000h,01fh,030h,060h,067h,063h,033h,01fh,000h	; 9a4b  .``~```..0`gc3..
	defb 063h,063h,063h,07fh,063h,063h,063h,000h,03fh,00ch,00ch,00ch,00ch,00ch,03fh,000h	; 9a5b  ccc.ccc.?.....?.
	defb 003h,003h,003h,003h,003h,063h,03eh,000h,063h,066h,06ch,078h,07ch,06eh,067h,000h	; 9a6b  .....c>.cflx|ng.
	defb 030h,030h,030h,030h,030h,030h,03fh,000h,063h,077h,07fh,07fh,06bh,063h,063h,000h	; 9a7b  000000?.cw..kcc.
	defb 063h,073h,07bh,07fh,06fh,067h,063h,000h,03eh,063h,063h,063h,063h,063h,03eh,000h	; 9a8b  cs{.ogc.>ccccc>.
	defb 07eh,063h,063h,063h,07eh,060h,060h,000h,03eh,063h,063h,063h,06fh,066h,03dh,000h	; 9a9b  ~ccc~``.>cccof=.
	defb 07eh,063h,063h,067h,07ch,06eh,067h,000h,03ch,066h,060h,03eh,003h,063h,03eh,000h	; 9aab  ~ccg|ng.<f`>.c>.
	defb 03fh,00ch,00ch,00ch,00ch,00ch,00ch,000h,063h,063h,063h,063h,063h,063h,03eh,000h	; 9abb  ?.......cccccc>.
	defb 063h,063h,063h,077h,03eh,01ch,008h,000h,063h,063h,06bh,07fh,07fh,077h,063h,000h	; 9acb  cccw>...cck..wc.
	defb 063h,077h,03eh,01ch,03eh,077h,063h,000h,033h,033h,033h,01eh,00ch,00ch,00ch,000h	; 9adb  cw>.>wc.333.....
	defb 07fh,007h,00eh,01ch,038h,070h,07fh,000h,000h,000h,000h,03ch,03ch,000h,000h,000h	; 9aeb  ....8p.....<<...
	defb 000h,000h,000h,07fh,07fh,000h,000h,000h,000h,000h,000h,000h,000h,018h,018h,000h	; 9afb  ................
	defb 018h,03ch,03ch,018h,018h,000h,018h,000h,03ch,042h,09dh,0a1h,0a1h,09dh,042h,03ch	; 9b0b  .<<.....<B....B<
	defb 001h,001h,001h,003h,003h,013h,013h,017h,09eh,09ch,0bdh,0ffh,0ffh,0efh,0cdh,081h	; 9b1b  ................
	defb 000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,001h,001h,000h,000h,003h	; 9b2b  ................
	defb 020h,020h,010h,00ch,003h,0c0h,038h,007h,000h,000h,000h,000h,000h,000h,000h,000h	; 9b3b    ....8.........
	defb 000h,004h,003h,000h,008h,007h,000h,00eh,0e0h,01fh,080h,070h,00fh,000h,0f0h,00fh	; 9b4b  ...........p....
	defb 000h,000h,000h,000h,000h,000h,000h,000h,001h,018h,007h,000h,030h,00eh,001h,070h	; 9b5b  ............0..p
	defb 0e0h,01fh,000h,0f0h,00fh,000h,0e0h,01fh,000h,000h,000h,000h,000h,000h,000h,001h	; 9b6b  ................
	defb 00fh,0c0h,03ch,003h,000h,0f0h,00fh,0e0h,0c0h,03fh,000h,0e0h,01fh,000h,0c0h,03fh	; 9b7b  ..<......?.....?
	defb 002h,001h,000h,004h,003h,000h,007h,000h,01fh,0c0h,03ch,003h,080h,078h,007h,0f0h	; 9b8b  ..........<..x..
	defb 080h,07fh,000h,0e0h,01fh,000h,0c0h,03fh,008h,007h,000h,010h,00fh,000h,03eh,001h	; 9b9b  .......?......>.
	defb 00fh,080h,078h,007h,000h,0f0h,00fh,0e0h,080h,07fh,000h,0e0h,01fh,000h,0c0h,03fh	; 9bab  ..x............?
	defb 070h,00fh,000h,060h,01eh,001h,000h,000h,01fh,000h,0f0h,00fh,000h,0e0h,01fh,000h	; 9bbb  p..`............
	defb 080h,07fh,000h,0c0h,03fh,000h,080h,07fh,000h,000h,000h,000h,0feh,0feh,000h,0feh	; 9bcb  ....?...........
	defb 0feh,000h,0feh,0bah,0d6h,06ch,038h,010h,000h,000h,0feh,000h,07ch,060h,07ch,00ch	; 9bdb  .....l8.....|`|.
	defb 07ch,000h,0feh,0feh,0bah,054h,028h,010h,000h,000h,07fh,07eh,07ch,046h,072h,060h	; 9beb  |....T(....~|Fr`
	defb 078h,072h,03ah,01ah,00eh,007h,003h,001h,0ffh,0feh,0fch,0e6h,0c2h,098h,0bch,09eh	; 9bfb  xr:.............
	defb 0ceh,067h,030h,01bh,008h,007h,003h,001h,0ffh,0fch,0dch,08ch,080h,090h,084h,080h	; 9c0b  .g0.............
	defb 0feh,07eh,096h,062h,002h,012h,042h,002h,0aah,03ch,03ch,018h,00bh,007h,003h,001h	; 9c1b  .~.b..B..<<.....
	defb 0aah,078h,078h,030h,0a0h,0c0h,080h,000h,0ffh,0ffh,0c3h,0c3h,0ffh,0c3h,0c3h,0ffh	; 9c2b  .xx0............
	defb 0e1h,070h,038h,01ch,00eh,007h,003h,001h,000h,000h,060h,010h,00ch,005h,002h,00ch	; 9c3b  .p8.......`.....
	defb 000h,011h,067h,00eh,01dh,01bh,01bh,00dh,000h,000h,000h,01bh,03fh,03ah,06ah,077h	; 9c4b  ..g.........?:jw
	defb 0beh,0ddh,0d2h,094h,0c9h,0a2h,088h,0d2h,080h,040h,028h,010h,067h,00fh,01ah,01dh	; 9c5b  .........@(.g...
	defb 01eh,0c7h,022h,0aeh,06dh,02eh,01dh,03ah,01eh,03fh,035h,01ah,0b5h,0eah,055h,0aah	; 9c6b  ..".m..:.?5...U.
	defb 0a8h,05ah,02dh,0dah,022h,049h,025h,04ah,000h,000h,020h,012h,009h,005h,002h,00ch	; 9c7b  .Z-."I%J.. .....
	defb 001h,003h,086h,06dh,02dh,066h,02fh,00dh,008h,008h,024h,040h,01fh,03eh,039h,05fh	; 9c8b  ...m-f/...$@.>9_
	defb 0d2h,014h,02bh,089h,054h,029h,0e4h,012h,001h,001h,001h,003h,003h,013h,013h,017h	; 9c9b  ..+.T)..........
	defb 09eh,09ch,0bdh,0ffh,0ffh,0efh,0cdh,081h,000h,000h,000h,009h,012h,026h,07fh,0feh	; 9cab  .............&..
	defb 01fh,01fh,007h,00bh,013h,000h,000h,000h,000h,002h,004h,018h,038h,070h,0e0h,040h	; 9cbb  ............8p.@
	defb 048h,0f0h,0e0h,0c8h,0d0h,0e0h,0c0h,080h,002h,002h,01fh,009h,007h,019h,038h,0f8h	; 9ccb  H.............8.
	defb 075h,032h,032h,038h,018h,00ch,006h,002h,002h,002h,01fh,009h,007h,009h,038h,0f8h	; 9cdb  u228..........8.
	defb 07dh,05ah,0d2h,0b0h,090h,090h,0f0h,060h,000h,008h,00eh,03eh,077h,0ceh,0b9h,0f3h	; 9ceb  }Z.....`...>w...
	defb 0e4h,0c0h,001h,000h,000h,001h,003h,003h,020h,034h,06ah,0ech,032h,03fh,00ch,088h	; 9cfb  ........ 4j.2?..
	defb 0d8h,0bch,03ch,06eh,0d8h,0d8h,030h,0e0h,000h,000h,000h,012h,032h,035h,037h,03fh	; 9d0b  ..<n..0.....257?
	defb 00ch,01fh,03eh,03bh,019h,000h,000h,000h	; 9d1b  ..>;....

; ----------------------------------------------------------------------
; DATOS dibujos_desafio_datos: Los dibujos de los enemigos de los 8 desafios
;   ([color][dibujo]); algunos comparten bytes con los del guion principal
;   (0x9D24, 0x9D54, 0x9D65)
;   0x9d23..0x9f80  (605 bytes)
DATA_dibujos_desafio_datos:
	defb 009h,000h,000h,000h,012h,072h,075h,077h,03fh,01ch,03fh,07eh,03bh,008h,000h,000h	; 9d23  .....ruw?.?~;...
	defb 000h,000h,006h,00fh,00eh,00ch,07dh,07fh,07dh,03eh,02dh,00fh,007h,001h,003h,000h	; 9d33  ......}.}>-.....
	defb 000h,000h,000h,000h,020h,0c0h,048h,0f0h,0d0h,0e4h,04eh,0feh,0fch,0e0h,0e0h,0e0h	; 9d43  .... .H...N.....
	defb 000h,000h,000h,000h,011h,017h,00dh,007h,00ch,00fh,01ah,03ah,03bh,039h,000h,000h	; 9d53  ...........:;9..
	defb 000h,005h,000h,000h,000h,021h,017h,00dh,007h,00ch,01fh,03ah,07ah,073h,071h,000h	; 9d63  .....!.....:zsq.
	defb 000h,000h,000h,001h,001h,001h,000h,07dh,0ffh,0fah,067h,00dh,00bh,00eh,000h,001h	; 9d73  .......}..g.....
	defb 001h,000h,000h,000h,000h,000h,0d0h,060h,0f0h,050h,06eh,0c0h,060h,0e0h,0e0h,0e0h	; 9d83  .......`.Pn.`...
	defb 0e0h,0c0h,000h,006h,02ch,020h,05bh,052h,005h,065h,000h,002h,01dh,025h,056h,049h	; 9d93  ...., [R.e...%VI
	defb 01eh,025h,000h,066h,089h,063h,02ch,0c5h,0bah,025h,000h,032h,06dh,009h,064h,018h	; 9da3  .%.f.c,..%.2m.d.
	defb 0a3h,094h,000h,000h,000h,000h,001h,001h,003h,003h,001h,001h,001h,001h,000h,000h	; 9db3  ................
	defb 000h,000h,000h,000h,000h,000h,000h,000h,000h,000h,001h,002h,004h,000h,000h,000h	; 9dc3  ................
	defb 000h,000h,000h,000h,000h,000h,010h,0e0h,0e0h,0e0h,000h,000h,000h,000h,000h,000h	; 9dd3  ................
	defb 000h,000h,000h,000h,000h,000h,040h,040h,0e0h,0e0h,040h,040h,040h,040h,000h,000h	; 9de3  ......@@..@@@@..
	defb 000h,000h,000h,000h,000h,000h,002h,002h,007h,007h,002h,002h,002h,002h,000h,000h	; 9df3  ................
	defb 000h,000h,000h,008h,019h,029h,049h,07dh,009h,008h,000h,0c6h,029h,029h,029h,029h	; 9e03  .....)I}....))))
	defb 029h,0c6h,000h,038h,045h,045h,039h,045h,045h,038h,000h,098h,0a5h,0a5h,0a5h,0a5h	; 9e13  )..8EE9EE8......
	defb 0a5h,098h,000h,0bch,0a1h,0a1h,0b9h,085h,085h,0b8h,000h,098h,0a1h,0a1h,0b9h,0a5h	; 9e23  ................
	defb 0a5h,098h,000h,062h,095h,015h,025h,045h,085h,0f2h,000h,022h,055h,055h,055h,055h	; 9e33  ...b..%E..."UUUU
	defb 055h,022h,000h,0f2h,015h,065h,015h,015h,095h,062h,00dh,000h,000h,000h,002h,02ah	; 9e43  U"...e...b.....*
	defb 039h,01bh,01bh,007h,003h,003h,011h,009h,006h,000h,000h,0ffh,000h,000h,000h,080h	; 9e53  9...............
	defb 0a8h,038h,0b0h,0b0h,0e0h,080h,080h,000h,000h,000h,000h,000h,000h,000h,002h,003h	; 9e63  .8..............
	defb 007h,006h,005h,003h,007h,007h,007h,008h,008h,007h,000h,000h,000h,000h,000h,080h	; 9e73  ................
	defb 020h,050h,0e0h,0c8h,0d8h,0bch,070h,000h,000h,000h,000h,000h,003h,000h,000h,001h	; 9e83   P....p.........
	defb 001h,005h,00dh,003h,01fh,01fh,03fh,033h,021h,021h,001h,000h,000h,000h,000h,000h	; 9e93  ......?3!!......
	defb 000h,00eh,01fh,02fh,003h,003h,003h,004h,008h,000h,000h,000h,000h,000h,000h,000h	; 9ea3  .../............
	defb 0c8h,050h,020h,0d8h,0c8h,0e0h,0f0h,070h,070h,020h,040h,000h,000h,00ah,000h,000h	; 9eb3  .P ....pp @.....
	defb 000h,001h,023h,027h,03fh,02bh,037h,01dh,00dh,005h,001h,000h,000h,000h,000h,000h	; 9ec3  ..#'?+7.........
	defb 006h,00ch,01ch,017h,013h,01fh,01fh,013h,005h,009h,013h,000h,000h,000h,000h,000h	; 9ed3  ................
	defb 000h,000h,000h,0e0h,0e0h,0e0h,0e0h,0e4h,0bch,098h,0f0h,000h,000h,000h,007h,000h	; 9ee3  ................
	defb 000h,006h,002h,001h,0fdh,07fh,01dh,001h,001h,001h,001h,001h,000h,000h,000h,004h	; 9ef3  ................
	defb 006h,00fh,00fh,007h,007h,003h,000h,001h,002h,004h,008h,010h,000h,000h,000h,000h	; 9f03  ................
	defb 000h,010h,030h,09ch,0a8h,0c0h,0f0h,07ch,07eh,03fh,00ch,000h,000h,000h,000h,004h	; 9f13  ..0....|~?......
	defb 006h,00eh,01fh,01ch,019h,01ch,05fh,06fh,067h,071h,07bh,07fh,06fh,067h,003h,003h	; 9f23  ......_ogq{.og..
	defb 000h,004h,00dh,01dh,039h,07dh,0f9h,0d8h,01fh,01fh,00fh,01fh,03bh,030h,000h,000h	; 9f33  ....9}......;0..
	defb 07ch,0fch,0fbh,087h,097h,0c7h,0e7h,0feh,07ch,000h,02eh,0fch,0f8h,070h,0e0h,0c0h	; 9f43  |.......|....p..
	defb 006h,080h,050h,020h,050h,008h,005h,003h,003h,01fh,07fh,07dh,0f1h,0c3h,003h,003h	; 9f53  ..P P......}....
	defb 002h,0ffh,020h,060h,0e0h,0e0h,0c2h,0deh,0fch,0f8h,030h,090h,0f8h,0bch,08ch,000h	; 9f63  .. `......0.....
	defb 000h,000h,080h,050h,020h,050h,008h,006h,07fh,0ffh,0ffh,03fh,003h	; 9f73  ...P P.....?.

; ----------------------------------------------------------------------
; DATOS pasos_velocidad_0: La fila de la velocidad 0 de la tabla de pasos:
;   nunca se lee (con velocidad 0, 0x4F3C salta antes; 0 lecturas en 75.000
;   cuadros de prueba). Lleva bytes de dibujo
;   0x9f80..0x9f96  (22 bytes)
DATA_pasos_velocidad_0:
	defb 003h,003h,003h,003h,002h,010h,030h,070h,070h,0f0h,0e0h,0e0h,0c0h,038h,09eh,0feh	; 9f80  ......0pp....8..
	defb 0fch,08ch,000h,000h,000h,0ffh	; 9f90

; ----------------------------------------------------------------------
; DATOS firma: "BY FUKASHI": la firma del programador, en ASCII, dentro de la
;   fila que no se lee
;   0x9f96..0x9fa0  (10 bytes)
DATA_firma:
	defb 042h,059h,020h,046h,055h,04bh,041h,053h,048h,049h	; 9f96  BY FUKASHI

; ----------------------------------------------------------------------
; DATOS pasos: El paso en y de cada direccion (32) para las velocidades 1, 2 y
;   3, en 1/16 de pixel con signo; la x es la misma fila 8 direcciones mas
;   alla. Las balas usan la fila 2 (0x9FC0)
;   0x9fa0..0xa000  (96 bytes)
DATA_pasos:
	defb 0e4h,0e5h,0e8h,0ech,0ech,0f2h,0f9h,000h,000h,007h,00eh,014h,014h,018h,01bh,01ch	; 9fa0  ................
	defb 01ch,01bh,018h,014h,014h,00eh,007h,000h,000h,0f9h,0f2h,0ech,0ech,0e8h,0e5h,0e4h	; 9fb0  ................
	defb 0d8h,0d9h,0ddh,0e4h,0e4h,0ech,0f6h,000h,000h,00ah,014h,01ch,01ch,023h,027h,028h	; 9fc0  .............#'(
	defb 028h,027h,023h,01ch,01ch,014h,00ah,000h,000h,0f6h,0ech,0e4h,0e4h,0ddh,0d9h,0d8h	; 9fd0  ('#.............
	defb 0c8h,0cah,0d0h,0d8h,0d8h,0e4h,0f2h,000h,000h,00eh,01ch,028h,028h,030h,036h,038h	; 9fe0  ...........((068
	defb 038h,036h,030h,028h,028h,01ch,00eh,000h,000h,0f2h,0e4h,0d8h,0d8h,0d0h,0cah,0c8h	; 9ff0  860((...........

; ----------------------------------------------------------------------
; ESPEJO 0xa000..0xc000  (8192 bytes): la mitad de 0x8000 vista otra vez (el cartucho no decodifica la A13)
; ----------------------------------------------------------------------
	org 0x0c000
