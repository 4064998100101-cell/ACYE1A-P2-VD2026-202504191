.global menu_mostrar
.global menu_leer_opcion

.equ SYS_READ,	63
.equ SYS_WRITE,	64
.equ STDIN_FD,	0
.equ STDOUT_FD,	1

.section .rodata

menu_texto:
	.asciz "\n+======================================+\n|            MENU PRINCIPAL            |\n+======================================+	\n| 1. Aplicar filtro sepia \n| 2. Aplicar escala de grises \n| 3. Aplicar negativo fotografico \n| 4. Ocultar mensaje en la imagen \n| 5. Extraer mensaje de la imagen \n| 6. Salir \n+======================================+\n Seleccione una opcion : "
menu_texto_len = .-menu_texto - 1

.section .bss
.align 4
opt_buf: .skip 16


.section .text
// vamos a imprimir el menu 

menu_mostrar:
	stp x29, x30, [sp, #-16]!
	mov x29, sp

	mov x0, #1
	ldr x1, =menu_texto
	mov x2, #menu_texto_len
	mov x8, #SYS_WRITE
	svc #0

	ldp x29, x30, [sp], #16
	ret

menu_leer_opcion:
	stp x29, x30, [sp, #-16]!
	mov x29, sp

	mov x0, #STDIN_FD
	ldr x1, =opt_buf
	mov x2, #15
	mov x8, #SYS_READ
	svc #0
	cmp x0, #0
	ble opt_invalida

	ldr  x1,=opt_buf
	ldrb w2, [x1]   	// primer caracter ingresado
	sub  w2, w2, #'0'
	cmp  w2, #1
	b.lt opt_invalida
	cmp  w2, #6
	b.gt opt_invalida

	uxtw x0, w2
	b    opt_ret

opt_invalida:
	mov	x0, #-1

opt_ret:
	ldp	x29, x30, [sp], #16
	ret


