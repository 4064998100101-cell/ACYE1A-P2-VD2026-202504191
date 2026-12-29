.global lsb_ocultar
.global lsb_extraer

.equ	SYS_WRITE, 		64
.equ 	STDOUT_FD,		1 
.equ 	MAX_EXTRACT,	100	

// ==============================================================================================================================
//						MACROS que no se para que pero bueno
// ==============================================================================================================================

.macro 	texto etiqueta, largo

	mov 	x0, #STDOUT_FD
	ldr 	x1, =\etiqueta
	mov 	x2, #\largo
	mov 	x8, #SYS_WRITE
	svc 	#0

.endm

// ==============================================================================================================================
// ==============================================================================================================================

// ==============================================================================================================================
//						DATOS CONSTANTES EN ASCIZ
// ==============================================================================================================================

.section .rodata

ruta_oculta: 		.asciz "/home/toco/proyectos/ACYE1A-P2-VD2026-202504191/tests/ocultar_mostrar/salida_oculta.bmp"
ruta_oculta_len		= . - ruta_oculta -1

msg_cap_err:		.asciz "Error el mensaje excede la capacidad de la imagen. \n"
msg_cap_err_len 	= . - msg_cap_err -1

msg_nul_err: 		.asciz "Error el mensaje no reconoce los bytes nulos"
msg_nul_err_len 	= . - msg_nul_err -1

msg_hide_ok:        .asciz "----------------------------------------\nMensaje oculto guardado en tests/ocultar_mostrar/salida_oculta.bmp\n"
msg_hide_ok_len     = . - msg_hide_ok - 1

msg_ext_hdr:        .asciz "----------------------------------------\nMensaje extraido: "
msg_ext_hdr_len     = . - msg_ext_hdr - 1

msg_no_valid:       .asciz "\nError La imagen no contiene un mensaje valido\n"
msg_no_valid_len    = . - msg_no_valid - 1

msg_sec_hdr:        .asciz "\n----------------------------------------\nTraza 2do caracter (antes > despues)\n----------------------------------------\n"
msg_sec_hdr_len     = . - msg_sec_hdr - 1

msg_arrow:          .asciz " > "
msg_arrow_len       = . - msg_arrow - 1

msg_sep_line:       .asciz "------------------------\n"
msg_sep_line_len    = . - msg_sep_line - 1

nl_str:             .asciz "\n"

msg_seg_letra1:     .asciz "Segunda letra: \""
msg_seg_letra1_len  = . - msg_seg_letra1 - 1

msg_seg_letra2:     .asciz "\" > "
msg_seg_letra2_len  = . - msg_seg_letra2 - 1

msg_tratando:       .asciz "tratando de ocultar: \""
msg_tratando_len    = . - msg_tratando - 1

msg_comilla_nl:     .asciz "\"\n"
msg_comilla_nl_len  = . - msg_comilla_nl - 1

msg_seg_solo:       .asciz "segunda letra: \""
msg_seg_solo_len    = . - msg_seg_solo - 1

//==============================================================================
// BUFFERS EN BSS
//==============================================================================
t_tratando:     .ascii "tratando de ocultar: \""
t_tratando_len = . - t_tratando
t_letra:        .ascii "\"\nsegunda letra: "
t_letra_len = . - t_letra
t_mayor:        .ascii " > "
t_mayor_len = . - t_mayor
t_r:            .ascii "R "
t_b:            .ascii "B "
t_g:            .ascii "G "

.section .bss
.align 4
last_msg_ptr:       .skip 8
last_msg_len:       .skip 8
ext_buf:            .skip 104
lsb_antes:          .skip 9
lsb_despues:        .skip 8
lsb_bits:           .skip 8
bin_out:            .skip 16
bin_byte_buf:       .skip 8

// ==============================================================================================================================
// ==============================================================================================================================

.section .text

//------------------------------------------------------------------------------
// print_bin8
// Imprime w0 (0..255) en binario de 8 bits (MSB -> LSB), sin salto de linea.
//------------------------------------------------------------------------------
print_bin8:
    stp    	 	x29, x30, [sp, #-16]!
    stp     	x19, x20, [sp, #-16]!
    stp    		x21, x22, [sp, #-16]!
    mov     	x29, sp

    and     	w19, w0, #0xFF
    ldr     	x20, =bin_byte_buf
    mov     	x21, #0                 // i = 0..7

.Lpbin_loop:
    cmp     	x21, #8
    b.hs    	.Lpbin_write
    mov     	w22, #7
    sub     	w22, w22, w21           // shift = 7 - i
    lsr     	w0, w19, w22
    and     	w0, w0, #1
    add     	w0, w0, #'0'
    strb    	w0, [x20, x21]
    add     	x21, x21, #1
    b       	.Lpbin_loop

.Lpbin_write:
    mov     	x0, #STDOUT_FD
    mov     	x1, x20
    mov     	x2, #8
    mov     	x8, #SYS_WRITE
    svc     	#0

    ldp     	x21, x22, [sp], #16
    ldp     	x19, x20, [sp], #16
    ldp     	x29, x30, [sp], #16
    ret
// ==============================================================================================================================
// 							OPCION 4: ocultar un mensaje 
// ==============================================================================================================================

lsb_ocultar:
	stp 		x29, x30, [sp, #-16]!
	stp 		x19, x20, [sp, #-16]!
	stp 		x21, x22, [sp, #-16]!
	stp 		x23, x24, [sp, #-16]!
	stp 		x25, x26, [sp, #-16]!
	stp 		x27, x28, [sp, #-16]!
	mov 		x29, sp

	mov 		x19, x0				// x19 =bmp_info
	mov 		x20, x1				// mensaje 	
	mov 		x21, x2 			// longitud del mensaje (longitud_msg)

	ldr 		x5, =last_msg_ptr
	str 		x20, [x5]
	ldr 		x5, =last_msg_len
	str 		x21, [x5]

	ldr 		x22, [x19, #16]		//x22 = ancho
	ldr 		x23, [x19, #24]		//x23 = alto
	ldr 		x24, [x19, #32]		//x24 = funcion stride
	ldr 		x25, [x19, #40] 	//x25 = base de los pixele

	// Validamos la capacidad (longitud_msg + 1)*8 <= ancho*alto*3
    cmp         x21, #100                                                               //MAXIMO DE la longitud de los mensajes
    b.hi        .Lhide_err_cap
	add 		x5, x21, #1  		// longitud_msg + 1
	lsl 		x5, x5, #3			// (longitud_msg + 1 )*8

	mul 		x6, x22, x23
	mov 		x7, #3
	mul 		x6, x6, x7
	cmp 		x5, x6

	b.hi		.Lhide_err_cap
	mov 		x7, #0

.Lchk_null_loop:

	cmp 		x7, x21				// x21 == longitud del mensaje, x7 == es nuestro contador de espacios en la longitud
	b.hs 		.Lchk_null_ok
	ldrb 		w8, [x20, x7]       // extrae a w8 los valores de x20 
	cbz 		w8, .Lhide_err_nul  // compara si no hay un valor cero o nulo
	add 		x7, x7, #1
	b 			.Lchk_null_loop

.Lchk_null_ok:

	mov 		x26, #0				// y (fila)
	mov 		x27, #0				// byte en la fila
	mov 		x7, #3
	mul 		x28, x22, x7		// row_bytes = ancho *3
	mov 		x9, #0				// indice de caracter actual

.Lhide_char_loop:

	cmp 		x9, x21
	b.hi 		.Lhide_done			// ya se escribio el '\0'
	b.eq 		.Lhide_set_null
	ldrb 		w10, [x20, x9]
	b 			.Lhide_write_bits

.Lhide_set_null:

	mov 		w10, #0

.Lhide_write_bits:

	mov 		w11, #0
	mov 		w15, w10

.Lhide_bit_loop:
	mul 	    x12, x26, x24
	add 		x12, x25, x12
	add 		x12, x12, x27

	ldrb	    w13, [x12]
	and 		w14, w15, #1		// bit actual
	and 		w16, w13, #0xFE		// limpiar LSB
	orr 		w16, w16, w14		// insertar bit
	strb 		w16, [x12]

// Registrar traza si estamos en el 2d0 caracter (x9 == 1)
	cmp     	x9, #2                                                                     // cambios + 1
    b.ne    	9f
    cbnz    	w11, 9f
    ldr     	x0, =lsb_antes
    strb    	w13, [x0, #8]
    9:  cmp     x9, #1                                                                     //cambios
    b.ne    	.Lhide_adv_cursor
    ldr     	x0, =lsb_antes
    strb    	w13, [x0, x11]
    ldr     	x0, =lsb_despues
    strb    	w16, [x0, x11]
    ldr     	x0, =lsb_bits
    strb    	w14, [x0, x11]

.Lhide_adv_cursor:

	add 		x27, x27, #1
	cmp 		x27, x28
	b.lo 		.Lhide_next_bit
	mov 		x27, #0
	add 		x26, x26, #1

.Lhide_next_bit:

	lsr 		w15, w15, #1
	add 		w11, w11, #1
	cmp 		w11, #8
	b.lo 		.Lhide_bit_loop
	add 		x9, x9, #1
	b 			.Lhide_char_loop

.Lhide_done:

	ldr 		x0, =ruta_oculta
	mov 		x1, x19
	bl 			bmp_guardar

	ldr 		x5, =last_msg_len
	ldr 		x1, [x5]
    // tamañao del mensaje         
	cmp 		x1, #1                                                              // cambios
	b.lo 		.Lhide_ok_ret
	ldr 		x5, =last_msg_ptr
	ldr 		x0, [x5]
 	bl 			lsb_print_segundo_caracter

.Lhide_ok_ret:

	mov 		x0, #0
	b 			.Lhide_exit


.Lhide_err_nul:
    texto   msg_nul_err, msg_nul_err_len
    mov     x0, #-1
    b       .Lhide_exit

// error si no cumple con la desigualdad de capacidad
.Lhide_err_cap:

    texto   	msg_cap_err, msg_cap_err_len
    mov     	x0, #-1
    b       	.Lhide_exit

.Lhide_exit:
    ldp    		x27, x28, [sp], #16
    ldp     	x25, x26, [sp], #16
    ldp     	x23, x24, [sp], #16
    ldp     	x21, x22, [sp], #16
    ldp     	x19, x20, [sp], #16
    ldp     	x29, x30, [sp], #16
    ret	
// -------------------------------------------------------------------------------------------
// imprime los 8 bytes modificados del 2do caracter (indice1) y los 8 bits
// -------------------------------------------------------------------------------------------

lsb_print_segundo_caracter:             // x20 = mensaje, x21 = longitud
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!

    texto   t_tratando, t_tratando_len
    mov     x0, #STDOUT_FD
    mov     x1, x20
    mov     x2, x21
    mov     x8, #SYS_WRITE
    svc     #0
    texto   t_letra, t_letra_len
    mov     x0, #STDOUT_FD
    add     x1, x20, #1                                                         // segunda letra, cambios
    mov     x2, #1
    mov     x8, #SYS_WRITE
    svc     #0
    texto   t_mayor, t_mayor_len
    ldrb    w0, [x20, #1]                                                       // cambios
    bl      print_bin8
    texto   nl_str, 1

    mov     x22, #0                     // i = 0..7
.Ltr_loop:
    cmp     x22, #0                     // etiquetas solo en las 3 primeras
    b.ne    1f
    texto   t_r, 2
1:  cmp     x22, #1
    b.ne    2f
    texto   t_b, 2
2:  cmp     x22, #2
    b.ne    3f
    texto   t_g, 2
3:  ldr     x19, =lsb_antes
    ldrb    w0, [x19, x22]
    bl      print_bin8
    texto   msg_arrow, msg_arrow_len
    ldr     x19, =lsb_despues
    ldrb    w0, [x19, x22]
    bl      print_bin8
    texto   nl_str, 1
    cmp     x22, #2                     // separador cada 3 bytes
    b.eq    4f
    cmp     x22, #5
    b.ne    5f
4:  texto   msg_sep_line, msg_sep_line_len
5:  add     x22, x22, #1
    cmp     x22, #8
    b.lo    .Ltr_loop

    ldr     x19, =lsb_antes
    ldrb    w0, [x19, #8]               // noveno byte: no lo usa esta letra
    bl      print_bin8
    texto   nl_str, 1
    texto   msg_sep_line, msg_sep_line_len
    ldrb    w0, [x20, #1]                                                       // cambios
    bl      print_bin8
    texto   nl_str, 1

    texto  msg_hide_ok, msg_hide_ok_len

    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret


// ==============================================================================================================================
// 							OPCION 5: mostrar un mensaje 
// ==============================================================================================================================

lsb_extraer:
	stp    		x29, x30, [sp, #-16]!
    stp     	x19, x20, [sp, #-16]!
    stp     	x21, x22, [sp, #-16]!
    stp     	x23, x24, [sp, #-16]!
    stp     	x25, x26, [sp, #-16]!
    stp     	x27, x28, [sp, #-16]!
    mov     	x29, sp

	mov 		x19, x0  					// informacion del archivo bmp
	ldr 		x20, [x19, #16]				// ancho del archivo
	ldr 		x21, [x19, #24]				// alto del archivo
	ldr 		x22, [x19, #32]				// stride
	ldr 		x23, [x19, #40]				// base de pixele

	mov 		x7, #3
	mul 		x24, x20, x7				// row_bytes = ancho *3

// apuntadores 

	mov 		x25, #0						// y (fila)
	mov 		x26, #0						// byte en la fila
	mov 		x27, #0						// caracteres leidos
	ldr 		x28, =ext_buf

.Lext_char_loop:
	cmp 		x27, #MAX_EXTRACT
	b.hi 		.Lext_no_valid

	mov 		w10, #0
	mov 		w11, #0

.Lext_bit_loop:

	cmp 		x25, x21
	b.hs 		.Lext_no_valid
	
	mul 		x12, x25, x22
	add 		x12, x23, x12
	add 		x12, x12, x26

	ldrb 		w13, [x12]
	and 		w13, w13, #1
	lsl 		w13, w13, w11
	orr 		w10, w10, w13

	add 		x26, x26, #1
	cmp 		x26, x24
	b.lo 		.Lext_next_bit
	mov 		x26, #0
	add 		x25, x25, #1

.Lext_next_bit:

	add 		w11, w11, #1
	cmp 		w11, #8
	b.lo 		.Lext_bit_loop

	cbz 		w10, .Lext_found_null

	strb 		w10, [x28, x27]
	add 		x27, x27, #1
	b 			.Lext_char_loop

.Lext_found_null:
    strb    	wzr, [x28, x27]
    texto   	msg_ext_hdr, msg_ext_hdr_len

    mov     	x0, #STDOUT_FD
    mov     	x1, x28
    mov     	x2, x27
    mov     	x8, #SYS_WRITE
    svc     	#0

    texto   	nl_str, 1
    mov     	x0, x27
    b       	.Lext_exit

.Lext_no_valid:
    texto   	msg_no_valid, msg_no_valid_len
    mov     	x0, #-1

.Lext_exit:
    ldp     	x27, x28, [sp], #16
    ldp     	x25, x26, [sp], #16
    ldp     	x23, x24, [sp], #16
    ldp     	x21, x22, [sp], #16
    ldp     	x19, x20, [sp], #16
    ldp     	x29, x30, [sp], #16
    ret    