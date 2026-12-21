.global bmp_validar_cabecera
.global bmp_calcular_stride

.section .text
bmp_validar_cabecera:
	mov x0, #0
	ret

bmp_calcular_stride:
	
	lsl x1, x0, #1
	add x1, x1, x0
	add x1, x1, #3
	lsr x1, x1, #2
	lsl x0, x1, #2
	ret


