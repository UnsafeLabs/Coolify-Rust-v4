; Ring buffer management and stack frame helpers
; Ring buffer layout:
;   Offset 0x0000 - 0xFFFF: 64KB data buffer
;   Offset 0x10000: ring_control structure (64 bytes)

section .bss
    align 4096
    global ring_buffer, ring_control
    ring_buffer: resb 65536
    ring_control: resb 64

section .text
    global rb_init, rb_write, rb_read, rb_available_write
    global rb_available_read, rb_set_eof, rb_set_error
    global rb_get_error, stack_frame_init

; rb_init() - initialize ring buffer control structure
rb_init:
    xor eax, eax
    mov [ring_control + 0], rax    ; write_pos = 0
    mov [ring_control + 8], rax    ; read_pos = 0
    mov qword [ring_control + 16], 16384  ; watermark = 16KB
    mov [ring_control + 24], rax    ; flags = 0
    mov [ring_control + 32], rax    ; bytes_total = 0
    mov [ring_control + 40], rax    ; stage_id = 0
    ret

; rb_write(data: rsi, len: rdx) -> rax (bytes written, or negative on overflow)
rb_write:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r12

    ; Check available write space
    call rb_available_write
    cmp rax, rdx
    jge .has_space
    ; Not enough space - write what fits
    mov rdx, rax
    test rdx, rdx
    jz .full

.has_space:
    ; Get current write position
    mov rax, qword [ring_control + 0]
    and eax, 0xFFFF
    mov rdi, ring_buffer
    add rdi, rax

    ; Calculate bytes until wrap
    mov rcx, 65536
    sub rcx, rax
    cmp rcx, rdx
    jg .no_wrap

    ; Need to wrap around
    push rcx
    push rdx
    ; Write first part to end of buffer
    call memcpy
    pop rdx
    pop rcx
    sub rdx, rcx
    ; Write second part from beginning
    mov rsi, ring_buffer
    mov rdi, ring_buffer
    call memcpy
    jmp .update

.no_wrap:
    call memcpy

.update:
    ; Atomically update write_pos
    lock xadd qword [ring_control + 0], rdx
    add qword [ring_control + 32], rdx
    mov rax, rdx

.done:
    pop r12
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

.full:
    xor eax, eax
    jmp .done

; rb_read(buf: rdi, len: rdx) -> rax (bytes read)
rb_read:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r12

    call rb_available_read
    cmp rax, rdx
    jge .has_data
    mov rdx, rax
    test rdx, rdx
    jz .empty

.has_data:
    mov rax, qword [ring_control + 8]
    and eax, 0xFFFF
    mov rsi, ring_buffer
    add rsi, rax

    mov rcx, 65536
    sub rcx, rax
    cmp rcx, rdx
    jg .no_wrap

    push rcx
    push rdx
    call memcpy
    pop rdx
    pop rcx
    sub rdx, rcx
    mov rdi, ring_buffer
    mov rsi, ring_buffer
    call memcpy
    jmp .update

.no_wrap:
    call memcpy

.update:
    lock xadd qword [ring_control + 8], rdx
    mov rax, rdx

.done:
    pop r12
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

.empty:
    xor eax, eax
    jmp .done

; rb_available_write() -> rax (available bytes for writing)
rb_available_write:
    mov rax, qword [ring_control + 0]
    mov rdx, qword [ring_control + 8]
    sub rax, rdx
    and eax, 0xFFFF
    neg rax
    add eax, 65536
    dec eax
    ret

; rb_available_read() -> rax (available bytes for reading)
rb_available_read:
    mov rax, qword [ring_control + 0]
    mov rdx, qword [ring_control + 8]
    sub rax, rdx
    and eax, 0xFFFF
    ret

; rb_set_eof()
rb_set_eof:
    lock or qword [ring_control + 24], RB_EOF
    ret

; rb_set_error()
rb_set_error:
    lock or qword [ring_control + 24], RB_ERROR
    ret

; rb_get_error() -> rax (non-zero if error flag set)
rb_get_error:
    mov rax, qword [ring_control + 24]
    and rax, RB_ERROR
    ret

; stack_frame_init() - initialize stack frame with local variables
; Creates 32-byte shadow space and saves preserved registers
stack_frame_init:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    push r12
    push r13
    push r14
    push r15
    ret

; stack_frame_destroy() - restore stack and registers
stack_frame_destroy:
    pop r15
    pop r14
    pop r13
    pop r12
    mov rsp, rbp
    pop rbp
    ret
