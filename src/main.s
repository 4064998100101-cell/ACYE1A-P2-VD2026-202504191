.global _start

.section .rodata
msg_prompt: .asciz "Ruta absoluta del archivo BMP: "
msg_prompt_len = . - msg_prompt

msg_rel_err: .asciz "Error: la ruta debe ser absoluta (iniciar con '/').\n"
msg_rel_err_len = . - msg_rel_err

.section .bss
.align 4
ruta_buf: .skip 512

.section .text
_start:
    // write(1, msg_prompt, msg_prompt_len)
    mov     x0, #1
    ldr     x1, =msg_prompt
    mov     x2, #msg_prompt_len
    mov     x8, #64
    svc     #0

    // read(0, ruta_buf, 511)
    mov     x0, #0
    ldr     x1, =ruta_buf
    mov     x2, #511
    mov     x8, #63
    svc     #0

    cmp     x0, #0
    ble     salir_error

    // Validar que inicie con '/'
    ldr     x1, =ruta_buf
    ldrb    w2, [x1]
    cmp     w2, #'/'
    b.ne    ruta_no_absoluta

    // TODO: quitar '\n' final, abrir archivo con openat y validar cabecera BMP
    mov     x0, #0
    mov     x8, #93
    svc     #0

ruta_no_absoluta:
    mov     x0, #1
    ldr     x1, =msg_rel_err
    mov     x2, #msg_rel_err_len
    mov     x8, #64
    svc     #0

salir_error:
    mov     x0, #1
    mov     x8, #93
    svc     #0
