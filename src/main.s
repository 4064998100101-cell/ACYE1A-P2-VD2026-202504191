.global _start

.equ SYS_READ,    63
.equ SYS_WRITE,   64
.equ SYS_CLOSE,   57
.equ SYS_EXIT,    93
.equ STDIN_FD,    0
.equ STDOUT_FD,   1

.section .rodata
msg_prompt:       .asciz "Ruta absoluta del archivo BMP: "
msg_prompt_len    = . - msg_prompt - 1

msg_rel_err:      .asciz "Error: la ruta debe ser absoluta (iniciar con '/')\n"
msg_rel_err_len   = . - msg_rel_err - 1

msg_ok_carga:     .asciz "Imagen BMP cargada correctamente en memoria\n"
msg_ok_carga_len  = . - msg_ok_carga - 1

msg_opt_err:      .asciz "Opcion invalida. Ingrese un numero del 1 al 6.\n"
msg_opt_err_len   = . - msg_opt_err - 1

msg_stub:         .asciz "Modulo pendiente de implementar\n"
msg_stub_len      = . - msg_stub - 1

msg_salir:        .asciz "Saliendo del programa\n"
msg_salir_len     = . - msg_salir - 1

.section .bss
.align 4
ruta_buf:         .skip 512
.align 3
bmp_info:         .skip 48

.section .text
_start:
    // 1. Imprimir prompt de ruta
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_prompt
    mov     x2, #msg_prompt_len
    mov     x8, #SYS_WRITE
    svc     #0

    // 2. Leer ruta desde stdin
    mov     x0, #STDIN_FD
    ldr     x1, =ruta_buf
    mov     x2, #511
    mov     x8, #SYS_READ
    svc     #0
    cmp     x0, #0
    ble     salir_error

    // 3. Reemplazar '\n' (10) o '\r' (13) por '\0'
    ldr     x1, =ruta_buf
    mov     x2, #0
    mov     x4, x0              // bytes leidos

limpiar_fin:
    cmp     x2, x4
    b.ge    validar_ruta
    ldrb    w3, [x1, x2]
    cmp     w3, #10
    b.eq    poner_nulo
    cmp     w3, #13
    b.eq    poner_nulo
    add     x2, x2, #1
    b       limpiar_fin

poner_nulo:
    strb    wzr, [x1, x2]

validar_ruta:
    ldrb    w2, [x1]
    cmp     w2, #'/'
    b.ne    ruta_no_absoluta

    // 4. Abrir, validar cabecera y cargar pixeles
    ldr     x0, =ruta_buf
    ldr     x1, =bmp_info
    bl      bmp_abrir_y_cargar
    cbnz    x0, salir_error

    // Confirmacion de carga exitosa
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_ok_carga
    mov     x2, #msg_ok_carga_len
    mov     x8, #SYS_WRITE
    svc     #0

menu_loop:
    bl      menu_mostrar
    bl      menu_leer_opcion

    cmp     x0, #1
    b.eq    opcion_sepia
    cmp     x0, #2
    b.eq    opcion_grises
    cmp     x0, #3
    b.eq    opcion_negativo
    cmp     x0, #4
    b.eq    opcion_ocultar
    cmp     x0, #5
    b.eq    opcion_extraer
    cmp     x0, #6
    b.eq    opcion_salir

    mov     x0, #STDOUT_FD
    ldr     x1, =msg_opt_err
    mov     x2, #msg_opt_err_len
    mov     x8, #SYS_WRITE
    svc     #0
    b       menu_loop

opcion_sepia:
    bl      recargar_bmp_original
    cbnz    x0, menu_loop
    ldr     x0, =bmp_info
    bl      filtro_sepia
    b       menu_loop

opcion_grises:
    bl      recargar_bmp_original
    cbnz    x0, menu_loop
    ldr     x0, =bmp_info
    bl      filtro_grises
    b       menu_loop

opcion_negativo:
    bl      recargar_bmp_original
    cbnz    x0, menu_loop
    ldr     x0, =bmp_info
    bl      filtro_negativo
    b       menu_loop

opcion_ocultar:
    ldr     x0, =bmp_info
    bl      lsb_ocultar
    b       menu_loop

opcion_extraer:
    ldr     x0, =bmp_info
    bl      lsb_extraer
    b       menu_loop

opcion_salir:
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_salir
    mov     x2, #msg_salir_len
    mov     x8, #SYS_WRITE
    svc     #0

    mov     x0, #0
    mov     x8, #SYS_EXIT
    svc     #0

ruta_no_absoluta:
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_rel_err
    mov     x2, #msg_rel_err_len
    mov     x8, #SYS_WRITE
    svc     #0
    b       salir_error

salir_error:
    mov     x0, #1
    mov     x8, #SYS_EXIT
    svc     #0

recargar_bmp_original:
    stp     x29, x30, [sp, #-16]!
    mov     x29, sp

    ldr     x1, =bmp_info
    ldr     w0, [x1]
    cmp     w0, #0
    ble     .Lrecargar_abrir        
    mov     x8, #SYS_CLOSE
    svc     #0

.Lrecargar_abrir:
    ldr     x0, =ruta_buf
    ldr     x1, =bmp_info
    bl      bmp_abrir_y_cargar

    ldp     x29, x30, [sp], #16
    ret