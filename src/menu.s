.global menu_mostrar

.section .rodata

menu_texto:
	.asciz "\n |    MENU PRINCIPAL    |\n 1. Aplicar filtro sepia \n 2. Aplicar escala de grises \n 3.Aplicar negativo fotografico \n 4. Ocultar mensaje en la imagen \n 5. Extraer mensaje de la imagen \n 6. Salir \n+----------------------+\n Seleccione una opcion : "
menu_texto_len = .-menu_texto - 1

.section .text
menu_mostrar:
	stp x29, x30, [sp, #-16]!
	mov x29, sp

	mov x0, #1
	ldr x1, =menu_texto
	mov x2, #menu_texto_len
	mov x8, #64
	svc #0

	ldp x29, x30, [sp], #16
	ret
