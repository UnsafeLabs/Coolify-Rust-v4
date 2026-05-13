%include "include/constants.inc"
%include "include/macros.inc"

section .bss
align 4096
global ring_buffer
ring_buffer: resb RING_SIZE
global ring_control
ring_control: resb CTRL_BYTES

section .text
FUNC ring_init
    ; out: rbx=ring_buffer base, rcx=write_pos 0, rdx=read_pos 0, r13=0
    lea rbx, [rel ring_buffer]
    lea rdi, [rel ring_control]
    xor rax, rax
    mov rcx, CTRL_BYTES / 8
    rep stosq
    mov qword [rel ring_control + CTRL_WATERMARK], 49152
    xor rcx, rcx
    xor rdx, rdx
    xor r13, r13
    ret

FUNC ring_write
    ; in: rsi=src, r8=len; out: rax=bytes written, r13=0 or -ENOSPC
    ; simple single-producer primitive for initial pipeline tests
    push rbx
    push r12
    lea rbx, [rel ring_buffer]
    mov rax, [rel ring_control + CTRL_WRITE_POS]
    mov r10, [rel ring_control + CTRL_READ_POS]
    mov r11, rax
    sub r11, r10
    mov r12, RING_SIZE
    sub r12, r11
    cmp r8, r12
    ja .no_space
    mov r10, r8
.copy_loop:
    test r10, r10
    je .copied
    mov r11, rax
    and r11, RING_MASK
    mov dl, [rsi]
    mov [rbx + r11], dl
    inc rsi
    inc rax
    dec r10
    jmp .copy_loop
.copied:
    mov [rel ring_control + CTRL_WRITE_POS], rax
    add [rel ring_control + CTRL_TOTAL], r8
    mov rax, r8
    xor r13, r13
    pop r12
    pop rbx
    ret
.no_space:
    mov r13, -28
    mov rax, r13
    pop r12
    pop rbx
    ret

FUNC ring_read
    ; in: rdi=dst, r8=max bytes; out: rax=bytes read
    push rbx
    lea rbx, [rel ring_buffer]
    mov rdx, [rel ring_control + CTRL_READ_POS]
    mov rcx, [rel ring_control + CTRL_WRITE_POS]
    sub rcx, rdx
    cmp rcx, r8
    cmova rcx, r8
    mov rax, rcx
.read_loop:
    test rcx, rcx
    je .done
    mov r10, rdx
    and r10, RING_MASK
    mov r11b, [rbx + r10]
    mov [rdi], r11b
    inc rdi
    inc rdx
    dec rcx
    jmp .read_loop
.done:
    mov [rel ring_control + CTRL_READ_POS], rdx
    xor r13, r13
    pop rbx
    ret
