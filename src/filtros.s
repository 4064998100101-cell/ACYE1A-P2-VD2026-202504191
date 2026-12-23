.global filtro_sepia
.global filtro_grises
.global filtro_negativo

.equ    SYS_WRITE, 64
.equ    STDOUT_FD, 1

.section .rodata
ruta_sepia:         .asciz "/home/toco/proyectos/ACYE1A-P2-VD2026-202504191/tests/salida_sepia.bmp"
ruta_grises:        .asciz "/home/toco/proyectos/ACYE1A-P2-VD2026-202504191/tests/salida_grises.bmp"
ruta_negativo:      .asciz "/home/toco/proyectos/ACYE1A-P2-VD2026-202504191/tests/salida_negativo.bmp"

msg_px_antes:   .asciz "[Filtro] Pixel(0,0) antes (R,G,B): "
msg_px_antes_len   = . - msg_px_antes - 1

msg_px_despues: .asciz "---> despues (R,G,B): "
msg_px_despues_len = . - msg_px_despues - 1 

msg_sepia_ok:   .asciz "Filtro sepia guardado en la carpeta tests\n"
msg_sepia_ok_len    = . - msg_sepia_ok - 1

msg_grises_ok:  .asciz "Filtro grises guardados en la carpeta tests\n"
msg_grises_ok_len   = . - msg_grises_ok - 1

msg_negativo_ok: .asciz "Filtro negativo guardao en la carpeta tests\n"
msg_negativo_ok_len = . - msg_negativo_ok - 1

coma_str:   .asciz ","
nl_str:     .asciz "\n"

.section .bss
.align 4
num_buf:    .skip 16
.align 4
px_orig:    .skip 4  // [0]=B, [1]=G, [2]=R

.section .text
// basicamente esta funcion nos permite validar los valores muy pequeños o muy grandes de los pixeles

clamp_u8:
    cmp     x0, #0
    csel    x0, xzr, x0, lt  //xzr siempre es cero funciona como un comparador si es menor que cero entonces se queda como cero
    cmp     x0, #255
    mov     x9, #255          // antes: x1
    csel    x0, x9, x0, gt      // antes: x1
    uxtb    w0, w0
    ret

print_u8:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x29, sp 

    uxtb    w19, w0
    ldr     x20, =num_buf 
    add     x20, x20, #15
    mov     x2, #0

    cbnz    w19, u8_loop
    mov     w3, #'0'
    sub     x20, x20, #1
    strb    w3, [x20]
    mov     x2, #1
    b       u8_write

u8_loop:
    cbz     w19, u8_write
    mov     w4, #10
    udiv    w5, w19, w4
    msub    w6, w5, w4, w19
    add     w6, w6, #'0'
    sub     x20, x20, #1
    strb    w6, [x20]
    add     x2, x2, #1
    mov     w19, w5
    b       u8_loop

u8_write:
    mov     x0, #STDOUT_FD
    mov     x1, x20
    mov     x8, #SYS_WRITE
    svc     #0
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret 

// en rgb vamos a usar el w0=R, w1=G, w2=B

print_rgb:

    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x19, x1     //G
    mov     x20, x2     //B

    bl      print_u8
    mov     x0, #STDOUT_FD
    ldr     x1, =coma_str
    mov     x2, #1
    mov     x8, #SYS_WRITE
    svc     #0

    mov     w0, w19
    bl      print_u8
    mov     x0, #STDOUT_FD
    ldr     x1, =coma_str
    mov     x2, #1
    mov     x8, #SYS_WRITE
    svc     #0

    mov     w0, w20
    bl      print_u8

    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16

    ret 

//Filtro de grises tiene como entrada (x0=bmp_info*), basicamente toda la informacion ya limpia del bmp
filtro_grises:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    stp     x23, x24, [sp, #-16]!
    stp     x25, x26, [sp, #-16]!
    mov     x29, sp 

    mov     x19, x0 
    ldr     x20, [x19, #16] // ancho del documento
    ldr     x21, [x19, #24] // alto del bmp
    ldr     x22, [x19, #32] // stride
    ldr     x23, [x19, #40] // Donde empienza los pixeles

    cbz     x23, gris_ret

    ldr     x0, =px_orig
    ldrb    w1, [x23, #0]
    ldrb    w2, [x23, #1]
    ldrb    w3, [x23, #2]
    strb    w1, [x0, #0]  // escribe en el primer byte(X0,0) el primer pixel RGB (W1)
    strb    w2, [x0, #1]  // escribe en el segundo byrte
    strb    w3, [x0, #2]

    mov     x24, #0 //y=0

gris_y_loop:

    cmp     x24, x21 
    b.hs    gris_done  // si x24(y) es mayor o igual a x21(altura del doc) entonces marca el fin
    mul     x25, x24, x22 // fila=y*stride =x25 Puntero que terminara apuntando al inicio de la fila
    add     x25, x23, x25   // aumento en la fila
    mov     x26, #0

gris_x_loop:

    cmp     x26, x20
    b.hs    gris_y_next

    add     x1, x25, x26
    add     x1, x1, x26
    add     x1, x1, x26   // pixel = (fila + x)*3

    ldrb    w2, [x1, #0]    //B
    ldrb    w3, [x1, #1]    //G
    ldrb    w4, [x1, #2]    //R

    // funcion de altura para la escala de grises Y = (306*R + 601*G + 117*B+ 512 )/1024
    mov     x5, #306
    mul     x6, x4, x5     // 306*R
    mov     x5, #601
    madd    x6, x3, x5, x6 // 306*R + 601*G
    mov     x5, #117
    madd    x6, x2, x5, x6 // 306*R + 601*G + 117*B
    add     x6, x6, #512 // 306*R + 601*G + 117*B+ 512
    lsr     x6, x6, #10    // para poder ahorrarnos el dividir por 1024 cambiamos a 2^10
    mov     x0, x6
    bl      clamp_u8

    strb    w0, [x1, #0]
    strb    w0, [x1, #1]
    strb    w0, [x1, #2]

    add     x26, x26, #1
    b       gris_x_loop

gris_y_next:
    add     x24, x24, #1
    b       gris_y_loop

// Esta parte se encarga de repetir de forma constante la impresion antes y despues de la ejecucion
gris_done:

    mov     x0, #STDOUT_FD
    ldr     x1, =msg_px_antes
    mov     x2, #msg_px_antes_len
    mov     x8, #SYS_WRITE
    svc     #0

    ldr     x0, =px_orig
    ldrb    w2, [x0, #0]
    ldrb    w1, [x0, #1]
    ldrb    w0, [x0, #2]
    bl      print_rgb
    
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_px_despues
    mov     x2, #msg_px_despues_len
    mov     x8, #SYS_WRITE
    svc     #0

    ldrb    w0, [x23, #2]
    ldrb    w1, [x23, #1]
    ldrb    w2, [x23, #0]
    bl      print_rgb

    mov     x0, #STDOUT_FD
    ldr     x1, =nl_str
    mov     x2, #1
    mov     x8, #SYS_WRITE
    svc     #0

    ldr     x0, =ruta_grises
    mov     x1, x19
    bl      bmp_guardar

    mov     x0, #STDOUT_FD
    ldr     x1, =msg_grises_ok
    mov     x2, #msg_grises_ok_len
    mov     x8, #SYS_WRITE
    svc     #0

gris_ret:
    ldp     x25, x26, [sp], #16
    ldp     x23, x24, [sp], #16
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16

    RET

filtro_sepia:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    stp     x23, x24, [sp, #-16]!
    stp     x25, x26, [sp, #-16]!
    mov     x29, sp 

    mov     x19, x0
    ldr     x20, [x19, #16] // ancho del documento
    ldr     x21, [x19, #24] // alto del bmp
    ldr     x22, [x19, #32] // stride
    ldr     x23, [x19, #40] // Donde empienza los pixeles

    ldr     x0, =px_orig
    ldrb    w1, [x23, #0]
    ldrb    w2, [x23, #1]
    ldrb    w3, [x23, #2]
    strb    w1, [x0, #0]
    strb    w2, [x0, #1]
    strb    w3, [x0, #2]

    mov     x24, #0 // y=0

sepia_y_loop:

    cmp     x24, x21
    b.hs    sepia_done
    mul     x25, x24, x22
    add     x25, x23, x25
    mov     x26, #0

sepia_x_loop:

    cmp     x26, x20
    b.hs    sepia_y_next
    
    add     x1, x25, x26
    add     x1, x1, x26
    add     x1, x1, x26

    ldrb    w2, [x1, #0]  // B
    ldrb    w3, [x1, #1]  // G
    ldrb    w4, [x1, #2]  // R

// R[sepia] = (402*R + 788*G + 194*B +512)/1024

    mov     x5, #402
    mul    x6, x4, x5
    mov     x5, #788
    madd    x6, x5, x3, x6
    mov     x5, #194
    madd    x6, x5, x2, x6
    add     x6, x6, #512
    lsr     x0, x6, #10
    bl      clamp_u8
    mov     w7, w0 // R

// G[sepia] = (357*R + 700*G + 173*B +512)/1024

    mov     x5, #357
    mul    x6, x4, x5
    mov     x5, #700
    madd    x6, x3, x5, x6
    mov     x5, #173
    madd    x6, x5, x2, x6
    add     x6, x6, #512
    lsr     x0, x6, #10
    bl      clamp_u8
    mov     w8, w0 // G

// B[sepia] = (278*R + 547*G + 135*B +512)/1024

    mov     x5, #278
    mul    x6, x4, x5
    mov     x5, #547
    madd    x6, x3, x5, x6
    mov     x5, #135
    madd    x6, x5, x2, x6
    add     x6, x6, #512
    lsr     x0, x6, #10
    bl      clamp_u8 // w0 = B
    

    strb    w0, [x1, #0]
    strb    w8, [x1, #1]
    strb    w7, [x1, #2]

    add     x26, x26, #1
    b       sepia_x_loop

sepia_y_next:

    add     x24, x24, #1
    b       sepia_y_loop

sepia_done:

    mov     x0, #STDOUT_FD
    ldr     x1, =msg_px_antes
    mov     x2, #msg_px_antes_len
    mov     x8, #SYS_WRITE
    svc     #0

    ldr     x0, =px_orig
    ldrb    w2, [x0, #0]
    ldrb    w1, [x0, #0]
    ldrb    w0, [x0, #2]
    bl      print_rgb
    
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_px_despues
    mov     x2, #msg_px_despues_len
    mov     x8, #SYS_WRITE
    svc     #0

    ldrb    w0, [x23, #2]
    ldrb    w1, [x23, #1]
    ldrb    w2, [x23, #0]
    bl      print_rgb

    mov     x0, #STDOUT_FD
    ldr     x1, =nl_str
    mov     x2, #1
    mov     x8, #SYS_WRITE
    svc     #0

    ldr     x0, =ruta_sepia
    mov     x1, x19
    bl      bmp_guardar

    mov     x0, #STDOUT_FD
    ldr     x1, =msg_sepia_ok
    mov     x2, #msg_sepia_ok_len
    mov     x8, #SYS_WRITE
    svc     #0

    ldp     x25, x26, [sp], #16
    ldp     x23, x24, [sp], #16
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16

    ret 

filtro_negativo:

    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    stp     x23, x24, [sp, #-16]!
    stp     x25, x26, [sp, #-16]!
    mov     x29, sp 

    mov     x19, x0
    ldr     x20, [x19, #16] // ancho del documento
    ldr     x21, [x19, #24] // alto del bmp
    ldr     x22, [x19, #32] // stride
    ldr     x23, [x19, #40] // Donde empienza los pixeles

    ldr     x0, =px_orig
    ldrb    w1, [x23, #0]
    ldrb    w2, [x23, #1]
    ldrb    w3, [x23, #2]
    strb    w1, [x0, #0]
    strb    w2, [x0, #1]
    strb    w3, [x0, #2]

    mov     x24, #0 // y=0

negativo_y_loop:

    cmp     x24, x21
    b.hs    negativo_done
    mul     x25, x24, x22
    add     x25, x23, x25
    mov     x26, #0

negativo_x_loop:

    cmp     x26, x20
    b.hs    negativo_y_next
    
    add     x1, x25, x26
    add     x1, x1, x26
    add     x1, x1, x26

    ldrb    w2, [x1, #0]  // B
    ldrb    w3, [x1, #1]  // G
    ldrb    w4, [x1, #2]  // R

    mov     w5, #255
    sub     w2, w5, w2   // R(negativo) = 255 - R
    sub     w3, w5, w3   // G(negativo) = 255 - G
    sub     w4, w5, w4   // B(negativo) = 255 - B
    

    strb    w2, [x1, #0]
    strb    w3, [x1, #1]
    strb    w4, [x1, #2]

    add     x26, x26, #1
    b       negativo_x_loop

negativo_y_next:

    add     x24, x24, #1
    b       negativo_y_loop

negativo_done:

    mov     x0, #STDOUT_FD
    ldr     x1, =msg_px_antes
    mov     x2, #msg_px_antes_len
    mov     x8, #SYS_WRITE
    svc     #0

    ldr     x0, =px_orig
    ldrb    w2, [x0, #0]
    ldrb    w1, [x0, #0]
    ldrb    w0, [x0, #2]
    bl      print_rgb
    
    mov     x0, #STDOUT_FD
    ldr     x1, =msg_px_despues
    mov     x2, #msg_px_despues_len
    mov     x8, #SYS_WRITE
    svc     #0

    ldrb    w0, [x23, #2]
    ldrb    w1, [x23, #1]
    ldrb    w2, [x23, #0]
    bl      print_rgb

    mov     x0, #STDOUT_FD
    ldr     x1, =nl_str
    mov     x2, #1
    mov     x8, #SYS_WRITE
    svc     #0

    ldr     x0, =ruta_negativo
    mov     x1, x19
    bl      bmp_guardar

    mov     x0, #STDOUT_FD
    ldr     x1, =msg_negativo_ok
    mov     x2, #msg_negativo_ok_len
    mov     x8, #SYS_WRITE
    svc     #0

    ldp     x25, x26, [sp], #16
    ldp     x23, x24, [sp], #16
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16

    ret 
    ret 