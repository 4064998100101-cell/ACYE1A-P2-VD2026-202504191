.global aes_main

.equ    SYS_READ,   63
.equ    SYS_WRITE,  64
.equ    SYS_CLOSE,  57
.equ    SYS_EXIT,   93
.equ    STDIN_FD,   0
.equ    STDOUT_FD,  1

.section .rodata
msg_prompt:         .asciz "Ruta absoluta del archivo BMP: "
msg_prompt_len      = . - msg_prompt - 1

msg_rel_err:        .asciz "Error: la ruta debe ser absoluta (iniciar con '/')\n"
msg_rel_err_len     = . - msg_rel_err - 1

msg_ok_carga:       .asciz "Imagen BMP cargada correctamente en memoria\n"
msg_ok_carga_len    = . - msg_ok_carga - 1

msg_err_carga:      .asciz "Error al cargar el archivo BMP\n"
msg_err_carga_len   = . - msg_err_carga - 1

.section .bss
.align 4
ruta_buf:           .skip 512
.align 4
bmp_info:           .skip 64

.section .text
aes_main:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x29, sp

    // 1. Pedir ruta absoluta del BMP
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
    ble     aes_ret

    // Quitar '\n' o '\r' al final de ruta_buf
    ldr     x1, =ruta_buf
    mov     x2, #0
trim_loop:
    cmp     x2, x0
    b.hs    trim_done
    ldrb    w3, [x1, x2]
    cmp     w3, #'\n'
    b.eq    trim_null
    cmp     w3, #'\r'
    b.eq    trim_null
    add     x2, x2, #1
    b       trim_loop
trim_null:
    strb    wzr, [x1, x2]
    b       trim_ready
trim_done:
    strb    wzr, [x1, x0]
trim_ready:

    // 3. Validar que inicie con '/'
    ldrb    w3, [x1, #0]
    cmp     w3, #'/'
    b.ne    ruta_no_absoluta

    // 4. Cargar BMP en memoria (ajusta firma si tu bmp.s espera otro orden)
    ldr     x0, =ruta_buf
    ldr     x1, =bmp_info
    bl      bmp_abrir_y_cargar
    cbnz    x0, carga_error

    mov     x0, #STDOUT_FD
    ldr     x1, =msg_ok_carga
    mov     x2, #msg_ok_carga_len
    mov     x8, #SYS_WRITE
    svc     #0

    // 5. Entrar al menu (si tu menu.s recibe bmp_info* en x0)
    ldr     x0, =bmp_info
    bl      menu_mostrar
    b       aes_ret

ruta_no_absoluta:
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_rel_err
    mov     x2, #msg_rel_err_len
    mov     x8, #SYS_WRITE
    svc     #0
    b       aes_ret

carga_error:
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_err_carga
    mov     x2, #msg_err_carga_len
    mov     x8, #SYS_WRITE
    svc     #0

aes_ret:
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret