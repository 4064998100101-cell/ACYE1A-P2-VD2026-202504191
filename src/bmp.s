.global bmp_abrir_y_cargar
.global bmp_calcular_stride
.global bmp_reservar_heap
.global bmp_guardar

.equ SYS_OPENAT,    56
.equ SYS_CLOSE,     57
.equ SYS_LSEEK,     62
.equ SYS_READ,      63
.equ SYS_WRITE,     64
.equ SYS_BRK,       214

.equ AT_FDCWD,      -100
.equ O_RDONLY,      0
.equ O_WR_CREATE,   577
.equ MODE_0644,     420
.equ SEEK_SET,      0

// Vamos a crear una seccion completa solo para los errores ese sera el rodata
.section .rodata

err_open:           .asciz "Error: no se pudo abrir el archivo\n"
err_open_len        = . - err_open - 1

err_header:         .asciz "Error: no se pudo leer la cabecera BMP\n"
err_header_len      = . - err_header - 1

err_sig:            .asciz "Error: Se esperaba un archivo BMP\n"
err_sig_len         = . - err_sig - 1

err_bpp:            .asciz "Error: solo se soportan BMP de 24 bits por pixel.\n"
err_bpp_len         = . - err_bpp - 1

err_comp:           .asciz "Error: archivo BMP comprimido no soportado\n"
err_comp_len        = . - err_comp - 1

err_offset:         .asciz "Error: offset de pixeles invalido (< 54).\n"
err_offset_len      = . - err_offset - 1

err_dims:           .asciz "Error: ancho o alto invalido (deben ser > 0).\n"
err_dims_len        = . - err_dims - 1

err_mem:            .asciz "Error: no se pudo reservar memoria con brk.\n"
err_mem_len         = . - err_mem - 1

err_global:         .asciz "Error: cometiste un error manco\n"
err_global_len      = . - err_global - 1

err_seek:           .asciz "Error: fallo al posicionar en el offset de pixeles.\n"
err_seek_len        = . - err_seek - 1

err_read_px:        .asciz "Error: lectura incompleta de la matriz de pixeles.\n"
err_read_px_len     = . - err_read_px - 1

err_save_open:      .asciz "Error: no se pudo crear el archivo BMP de salida.\n"
err_save_open_len   = . - err_save_open - 1

err_save_write:     .asciz "Error: error al escribir el archivo BMP de salida.\n"
err_save_write_len  = . - err_save_write - 1

.section .bss
.align 4

hdr_buf:            .skip 64

.section .text

bmp_calcular_stride:
    uxtw    x0, w0              // esta seccion se encarga de limpiar los 32 bits que se tienen
    lsl     x1, x0, #1
    add     x1, x1, x0
    add     x1, x1, #3          // (ancho * 3 + 3)
    lsr     x1, x1, #2          // (ancho * 3 + 3) / 4
    lsl     x0, x1, #2          // ((ancho * 3 + 3) / 4) * 4, devuelto en x0
    ret

bmp_reservar_heap:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x29, sp

    cbz     x0, brk_fail
    mov     x19, x0

    mov     x0, #0
    mov     x8, #SYS_BRK
    svc     #0
    cmp     x0, #0
    ble     brk_fail

    // Segunda fase de trabajo que permite ver los datos
    mov     x20, x0

    add     x0, x20, x19
    mov     x8, #SYS_BRK
    svc     #0
    add     x1, x20, x19
    cmp     x0, x1
    b.lo    brk_fail

    // Tercera fase de errores / retorno
    mov     x0, x20
    b       brk_done

brk_fail:
    ldr     x1, =err_mem
    mov     x2, #err_mem_len
    bl      write_msg
    mov     x0, #0

brk_done:
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

bmp_abrir_y_cargar:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    stp     x23, x24, [sp, #-16]!
    stp     x25, x26, [sp, #-16]!
    stp     x27, x28, [sp, #-16]!
    mov     x29, sp

    mov     x19, x0
    mov     x20, x1

    // Este es para abrir el archivo ingresado
    mov     x0, #AT_FDCWD
    mov     x1, x19
    mov     x2, #O_RDONLY
    mov     x3, #0
    mov     x8, #SYS_OPENAT
    svc     #0
    cmp     x0, #0
    blt     bmp_err_open
    mov     x21, x0

    // Lee el archivo que se selecciono
    mov     x0, x21
    ldr     x1, =hdr_buf
    mov     x2, #54
    mov     x8, #SYS_READ
    svc     #0
    cmp     x0, #54
    b.ne    bmp_err_header_close

    ldr     x22, =hdr_buf

    // Firma "BM" en la cabecera que nos permite validar si es un archivo BMP
    ldrb    w0, [x22, #0]
    ldrb    w1, [x22, #1]

    cmp     w0, #'B'
    b.ne    bmp_err_sig

    cmp     w1, #'M'
    b.ne    bmp_err_sig

    // Calculo / validacion del offset de los 54 bytes de cabecera
    ldr     w23, [x22, #10]
    cmp     w23, #54
    b.lo    bmp_err_offset

    // Alto y ancho siguiendo la convencion de codigo
    ldr     w25, [x22, #18]
    cmp     w25, #0
    ble     bmp_err_dims

    ldr     w26, [x22, #22]
    cmp     w26, #0
    b.eq    bmp_err_dims
    b.gt    alto_ok
    neg     w26, w26

alto_ok:
    ldrh    w4, [x22, #28]
    cmp     w4, #24
    b.ne    bmp_err_bpp

    ldr     w5, [x22, #30]
    cbnz    w5, bmp_err_comp

    mov     w0, w25
    bl      bmp_calcular_stride
    mov     x24, x0             // stride en x24 (conserva ancho en x25)
    uxtw    x26, w26
    mul     x27, x24, x26

    // Reservar para la matriz de pixeles
    mov     x0, x27
    bl      bmp_reservar_heap
    cbz     x0, bmp_err_close
    mov     x28, x0

    mov     x0, x21
    uxtw    x1, w23
    mov     x2, #SEEK_SET
    mov     x8, #SYS_LSEEK
    svc     #0
    cmp     x0, #0
    blt     bmp_err_seek

    mov     x22, #0             // bytes que estan siendo leidos

// Ciclo de lectura de los pixeles
leer_pixeles_loop:
    cmp     x22, x27
    b.hs    leer_pixeles_ok

    mov     x0, x21
    add     x1, x28, x22        // destino = buf_pixeles + bytes_leidos
    sub     x2, x27, x22        // faltantes = tam_matriz - bytes_leidos
    mov     x8, #SYS_READ
    svc     #0
    cmp     x0, #0
    ble     bmp_err_read_px
    add     x22, x22, x0
    b       leer_pixeles_loop

leer_pixeles_ok:
    // Cerrar archivo de entrada (ya esta todo en memoria)
    mov     x0, x21
    mov     x8, #SYS_CLOSE
    svc     #0

    // Guardar metadatos en struct salida
    str     xzr, [x20, #0]      // fd cerrado
    uxtw    x23, w23
    str     x23, [x20, #8]      // offset
    uxtw    x25, w25
    str     x25, [x20, #16]     // ancho
    str     x26, [x20, #24]     // alto_abs
    str     x24, [x20, #32]     // stride
    str     x28, [x20, #40]     // buf_pixeles

    mov     x0, #0
    b       bmp_ret

// Bloques de error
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

bmp_err_seek:
    ldr     x1, =err_seek
    mov     x2, #err_seek_len
    b       bmp_print_close

bmp_err_read_px:
    ldr     x1, =err_read_px
    mov     x2, #err_read_px_len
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

bmp_guardar:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    stp     x23, x24, [sp, #-16]!
    stp     x25, x26, [sp, #-16]!
    mov     x29, sp

    mov     x19, x0             // ruta de salida
    mov     x20, x1             // struct BmpInfo

    mov     x0, #AT_FDCWD
    mov     x1, x19
    mov     x2, #O_WR_CREATE
    mov     x3, #MODE_0644
    mov     x8, #SYS_OPENAT
    svc     #0
    cmp     x0, #0
    blt     save_err_open
    mov     x21, x0

    mov     x0, x21
    ldr     x1, =hdr_buf
    mov     x2, #54
    mov     x8, #SYS_WRITE
    svc     #0
    cmp     x0, #54
    b.ne    save_err_write_close

    ldr     x22, [x20, #24]     // alto_abs
    ldr     x23, [x20, #32]     // stride
    mul     x24, x22, x23       // total de bytes
    ldr     x25, [x20, #40]     // buf_pixeles

    mov     x26, #0             // bytes escritos

write_pixeles_loop:
    cmp     x26, x24
    b.hs    save_ok

    mov     x0, x21
    add     x1, x25, x26
    sub     x2, x24, x26
    mov     x8, #SYS_WRITE
    svc     #0
    cmp     x0, #0
    ble     save_err_write_close
    add     x26, x26, x0
    b       write_pixeles_loop

save_ok:
    mov     x0, x21
    mov     x8, #SYS_CLOSE
    svc     #0
    mov     x0, #0
    b       save_ret

save_err_open:
    ldr     x1, =err_save_open
    mov     x2, #err_save_open_len
    bl      write_msg
    mov     x0, #-1
    b       save_ret

save_err_write_close:
    ldr     x1, =err_save_write
    mov     x2, #err_save_write_len
    bl      write_msg
    mov     x0, x21
    mov     x8, #SYS_CLOSE
    svc     #0
    mov     x0, #-1

save_ret:
    ldp     x25, x26, [sp], #16
    ldp     x23, x24, [sp], #16
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

write_msg:
    stp     x29, x30, [sp, #-16]!
    mov     x0, #1
    mov     x8, #SYS_WRITE
    svc     #0
    ldp     x29, x30, [sp], #16
    ret

bmp_ret:
    ldp     x27, x28, [sp], #16
    ldp     x25, x26, [sp], #16
    ldp     x23, x24, [sp], #16
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret
