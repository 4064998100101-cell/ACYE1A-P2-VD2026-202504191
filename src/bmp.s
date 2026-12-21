.global bmp_abrir_y_cargar
.global bmp_calcular_stride
.global bmp_reservar_heap

.equ SYS_OPENAT, 56
.equ SYS_CLOSE,  57
.equ SYS_READ,   63
.equ SYS_WRITE,  64
.equ SYS_BRK,    214
.equ AT_FDCWD,   -100
.equ O_RDONLY,   0

//Vamos a crear una seccion completa solo para los errores ese sera el rodata

.section .rodata

err_open:  .asciz "Error: no se pudo abrir el archivo\n"
err_open_len = .- err_open - 1

err_header: .asciz "Error: no se pudo leer la cabecera BMP\n"
err_header_len = . - err_header - 1

err_sig:  .asciz "Error: Se esperaba un archivo BMP\n"
err_sig_len =. - err_sig - 1

err_bpp:  .asciz "Error: solo se soportan BMP de 24 bits por pixel. \n"
err_bpp_len = . - err_bpp -1

err_comp: .asciz "Error: al comprimir el archivo \n"
err_comp_len = . - err_comp - 1

err_offset: .asciz "Error: offset de pixeles invalido (< 54).\n"
err_offset_len   = . - err_offset - 1

err_dims:  .asciz "Error: ancho o alto invalido (deben ser > 0).\n"
err_dims_len = . - err_dims - 1

err_mem:  .asciz "Error: no se pudo reservar memoria con brk.\n"
err_mem_len  = . - err_mem - 1

err_global: .asciz "Error: cometiste un error manco\n"
err_global_len = . - err_global -1

.section .bss
.align 4

hdr_buf: .skip 64


.section .text

bmp_calcular_stride:
	uxtw x0, w0      // esta seccion se encarga de limpiar los 32 bits que se tienen
	lsl  x1, x0, #1 
	add  x1, x1, x0
	add  x1, x1, #3  // (ancho*3+3)
	lsr  x1, x1, #2  // (ancho*3+3)/4
	lsl  x1, x1, #2  // ((ancho*3+3)/4)*4
	ret 

bmp_reservar_heap:
	stp     x29, x30, [sp, #-16]!
	stp     x19, x20, [sp, #-16]!
	mov     x29, sp
	
	mov     x19, x0
	mov     x0, #0
	mov	x8, #SYS_BRK
	svc	#0
	cmp	x0, #0
	ble	brk_fail

// Segunda fase de trabajo que permite ver los datos
	mov	x20, x0

	add	x0, x20, x19
	mov	x8, #SYS_BRK
	svc	#0
	add 	x1, x20, x19
	cmp	x0, x1
	b.lo	brk_fail
// Tercera fase de errores
	
brk_fail:
	mov 	x0, #1
	ldr 	x1, =err_global
	mov	x2, #err_global_len
	mov 	x8, #SYS_WRITE
	svc     #0
	mov 	x0, #0

brk_done:
	ldp 	x19, x20, [sp], #16
	ldp	x29, x30, [sp], #16
	ret

bmp_abrir_y_cargar:

	stp	x29, x30, [sp, #-16]
	stp     x19, x20, [sp, #-16]
	stp     x21, x22, [sp, #-16]
	stp     x23, x24, [sp, #-16]
	mov	x29, sp

	mov	x19, x0
	mov	x20, x1

// Este es para abrir el archivo ingresado

	mov 	x0, #AT_FCDWD
	mov 	x1, x19
	mov	x2, #O_RDONLY
	mov 	x3, #0
	mov	x8, #SYS_OPENAT
	svc	#0
	cmp	x0, #0
	blt 	bmp_err_open
	mov 	x21, x0
// lee el archivo que se selecciono
	mov	x0, x21
	ldr	x1, =hdr_buf
	mov	x2, #54
	mov 	x8, #SYS_READ
	svc	#0
	cmp	x0, #54
	b.ne	bmp_err_header_close

	ldr	x22, =hdr_buf

// Firma "BM" en la cabecera que nos permite validar si es un archivo BMP
	ldrb	w0, [X22, #0]
	ldrb	w1, [X22, #1]
	
	cmp	w0, #'B'
	b.ne 	bmp_err_sig
	
	cmp	w1, #'M'
	b.ne	bmp_err_sig
	ldr	w23, [x22, #10]
	cmp	w23, #54
	b.lo 	bmp_err_offset

	ldr	w2, [x22, #18]	// lee el ancho
	ldr 	w3, [x22, #22]  // lee el alto
	cmp	w2, #0          // se compara que el ancho no sea cero
	ble	bmp_err_dims
	cmp	w3, #0		// revisa que el alto no sea cero
	ble	bmp_err_dims
	ldrh	w4, [x22, #28]
	cmp	w4, #24
	b.ne	bmp_err_bpp
	ldr	w5, [x22, #30]
	cbnz 	w5, bmp_err_comp
	

// Ahora vamos a calcular todo en conjunto 
	
	mov	w0, w2
	bl 	bmp_calcular_stride	// este en automatico se guarda en x0
	mov 	x24, x0			// stride guardado
	uxtw	x3, w3
	mul	x0, x24, x3
	bl 	bmp_reservar_heap
	cbz 	x0, bmp_err_close
	str	x21, [x20, #0]
	uxtw	x23, w23
	str 	x23, [x20, #8]
	uxtw	x2, w2
	str	x2, [x20, #16]
	str	x3, [x20, #24]
	str     x0, [x20, #32]
	mov 	x0, #0
	b 	bmp_ret

// bloques de error

bmp_err_open:
    mov     x0, #1
    ldr     x1, =err_open
    mov     x2, #err_open_len
    b       bmp_print_err_exit

bmp_err_header_close:
    mov     x0, #1
    ldr     x1, =err_header
    mov     x2, #err_header_len
    bl      write_msg
    b       bmp_err_close

bmp_err_sig:
    ldr     x1, =err_sig
    mov     x2, #err_sig_len
    b       bmp_print_close

bmp_err_offset:
    ldr     x1, =err_offset
    mov     x2, #err_offset_len
    b       bmp_print_close

bmp_err_dims:
    ldr     x1, =err_dims
    mov     x2, #err_dims_len
    b       bmp_print_close

bmp_err_bpp:
    ldr     x1, =err_bpp
    mov     x2, #err_bpp_len
    b       bmp_print_close

bmp_err_comp:
    ldr     x1, =err_comp
    mov     x2, #err_comp_len
    b       bmp_print_close

bmp_print_close:
    bl      write_msg

bmp_err_close:
    mov     x0, x21
    mov     x8, #SYS_CLOSE
    svc     #0
    mov     x0, #-1
    b       bmp_ret

bmp_print_err_exit:
    bl      write_msg
    mov     x0, #-1
    b       bmp_ret

write_msg:
    stp     x29, x30, [sp, #-16]!
    mov     x0, #1
    mov     x8, #SYS_WRITE
    svc     #0
    ldp     x29, x30, [sp], #16
    ret

bmp_ret:
    ldp     x23, x24, [sp], #16
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret
