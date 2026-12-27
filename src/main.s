<<<<<<< HEAD

=======
>>>>>>> origin/main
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
 
msg_opt_err:      .asciz "Opcion invalida. Ingrese un numero del 1 al 6.\n"
msg_opt_err_len   = . - msg_opt_err - 1
 
msg_salir:        .asciz "Saliendo del programa\n"
msg_salir_len     = . - msg_salir - 1
<<<<<<< HEAD
=======
msg_pedir_txt:    .asciz "Ingrese el mensaje:  "
msg_pedir_txt_len   = . -msg_pedir_txt -1
>>>>>>> origin/main
 
.section .bss
.align 4
msg_buf:            .skip 512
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
 
    // 5. Ciclo del menu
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
    bl      recargar
    cbnz    x0, carga_error
    ldr     x0, =bmp_info
    bl      filtro_sepia
    b       menu_loop
 
opcion_grises:
    bl      recargar
    cbnz    x0, carga_error
    ldr     x0, =bmp_info
    bl      filtro_grises
    b       menu_loop
 
opcion_negativo:
    bl      recargar
    cbnz    x0, carga_error
    ldr     x0, =bmp_info
    bl      filtro_negativo
    b       menu_loop
 
opcion_ocultar:
<<<<<<< HEAD
    ldr     x0, =bmp_info
=======

    bl      recargar
    cbnz    x0, carga_error
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_pedir_txt
    mov     x2, #msg_pedir_txt_len
    mov     x8, #SYS_WRITE
    svc     #0

    mov     x0, #STDIN_FD
    ldr     x1, =msg_buf
    mov     x2, #511
    mov     x8, #SYS_READ
    svc     #0
    cmp     x0, #0
    ble     menu_loop

    ldr     x1, =msg_buf
    mov     x2, #0                  // len
msg_trim_loop:
    cmp     x2, x0
    b.hs    msg_trim_done
    ldrb    w3, [x1, x2]
    cmp     w3, #'\n'
    b.eq    msg_trim_null
    cmp     w3, #'\r'
    b.eq    msg_trim_null
    add     x2, x2, #1
    b       msg_trim_loop
msg_trim_null:
    strb    wzr, [x1, x2]
    b       msg_trim_ready
msg_trim_done:
    strb    wzr, [x1, x2]
msg_trim_ready:

    // 3. Llamar a lsb_ocultar(bmp_info*, msg_ptr, msg_len)

    ldr     x0, =bmp_info
    ldr     x1, =msg_buf
    
    // x2 ya contiene la longitud sin '\n' ni '\0'
    
>>>>>>> origin/main
    bl      lsb_ocultar
    b       menu_loop
 
opcion_extraer:
<<<<<<< HEAD
=======
    bl      recargar
    cbnz    x0, carga_error
>>>>>>> origin/main
    ldr     x0, =bmp_info
    bl      lsb_extraer
    b       menu_loop
 
opcion_salir:
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_salir
    mov     x2, #msg_salir_len
    mov     x8, #SYS_WRITE
    svc     #0
 
<<<<<<< HEAD
    b       aes_ret             // volver a main.c
=======
    b       aes_ret                   // volver a main.c
>>>>>>> origin/main

recargar:
    stp     x29, x30, [sp, #-16]!
    ldr     x1, =bmp_info
<<<<<<< HEAD
    ldr     x0, [x1, #40]           // inicio del buffer actual
    mov     x8, #214                // brk: libera el buffer
    svc     #0
    ldr     x0, =ruta_buf
    ldr     x1, =bmp_info
    bl      bmp_abrir_y_cargar      // x0 = 0 si cargo bien
=======
    ldr     x0, [x1, #40]             // inicio del buffer actual
    mov     x8, #214                // brk: libera el buffer
    svc     #0
    ldr     x0, =ruta_buf
    ldr     x1, =bmp_info   
    bl      bmp_abrir_y_cargar        // x0 = 0 si cargo bien
>>>>>>> origin/main
    ldp     x29, x30, [sp], #16
    ret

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