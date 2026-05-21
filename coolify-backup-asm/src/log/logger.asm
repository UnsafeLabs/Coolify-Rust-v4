; Structured logger for coolify-backup-asm
; Outputs key=value pairs to stderr

section .bss
    log_buf: resb 4096
    log_pos: resq 1

section .text
    global log_init, log_write, log_write_keyval, log_flush
    global log_error, log_warn, log_info, log_debug
    extern strlen, itoa, sys_write

; log_init()
log_init:
    lea rdi,[rel log_buf]
    mov [log_pos],rdi
    mov byte [rdi],0
    ret

; log_write(msg:rdi) - write string to log buffer
log_write:
    push rdi
    call strlen
    mov rdx,rax
    pop rsi
    mov rdi,[log_pos]
    call memcpy
    add [log_pos],rax
    ret

; log_write_keyval(key:rdi,value:rdi)
log_write_keyval:
    call log_write
    mov rdi,[log_pos]
    mov byte [rdi],"="
    inc rdi
    mov [log_pos],rdi
    pop rsi
    call log_write
    mov rdi,[log_pos]
    mov byte [rdi]," "
    inc rdi
    mov [log_pos],rdi
    ret

; log_flush() - flush buffer to stderr
log_flush:
    lea rsi,[rel log_buf]
    mov rdi,2
    mov rdx,[log_pos]
    sub rdx,rsi
    call sys_write
    call log_init
    ret

; log_error(msg:rdi)
log_error:
    push rdi
    lea rdi,[rel .prefix]
    call log_write
    pop rdi
    call log_write
    call log_flush
    ret
.prefix: db "ERROR: ",0

; log_warn(msg:rdi)
log_warn:
    push rdi
    lea rdi,[rel .prefix]
    call log_write
    pop rdi
    call log_write
    call log_flush
    ret
.prefix: db "WARN: ",0

; log_info(msg:rdi)
log_info:
    push rdi
    lea rdi,[rel .prefix]
    call log_write
    pop rdi
    call log_write
    call log_flush
    ret
.prefix: db "INFO: ",0

; log_debug(msg:rdi)
log_debug:
    push rdi
    lea rdi,[rel .prefix]
    call log_write
    pop rdi
    call log_write
    call log_flush
    ret
.prefix: db "DEBUG: ",0

