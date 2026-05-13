%include "include/macros.inc"

section .text
FUNC asm_strlen
    ; in: rdi=null-terminated string; out: rax=length; preserves callee-saved regs
    xor rax, rax
.len_loop:
    cmp byte [rdi + rax], 0
    je .done
    inc rax
    jmp .len_loop
.done:
    ret

FUNC asm_strcmp
    ; in: rdi=a, rsi=b; out: rax=0 equal, non-zero signed byte diff
.cmp_loop:
    movzx eax, byte [rdi]
    movzx edx, byte [rsi]
    cmp al, dl
    jne .diff
    test al, al
    je .equal
    inc rdi
    inc rsi
    jmp .cmp_loop
.diff:
    sub eax, edx
    cdqe
    ret
.equal:
    xor eax, eax
    ret

FUNC asm_memcpy
    ; in: rdi=dst, rsi=src, r8=len; out: rax=dst
    mov rax, rdi
    mov rcx, r8
    rep movsb
    ret

FUNC asm_memset
    ; in: rdi=dst, sil=value, r8=len; out: rax=dst
    mov rax, rdi
    mov rcx, r8
    movzx eax, sil
    push rdi
    rep stosb
    pop rax
    ret

FUNC asm_atoi
    ; in: rdi=string; out: rax=unsigned integer parsed until non-digit
    xor rax, rax
.atoi_loop:
    movzx rdx, byte [rdi]
    cmp dl, '0'
    jb .atoi_done
    cmp dl, '9'
    ja .atoi_done
    imul rax, rax, 10
    sub rdx, '0'
    add rax, rdx
    inc rdi
    jmp .atoi_loop
.atoi_done:
    ret

FUNC asm_itoa
    ; in: rdi=value, rsi=buffer; out: rax=len; writes decimal and NUL
    mov rax, rdi
    mov r9, rsi
    test rax, rax
    jne .nonzero
    mov byte [rsi], '0'
    mov byte [rsi+1], 0
    mov eax, 1
    ret
.nonzero:
    xor rcx, rcx
    mov r10, 10
.push_digits:
    xor rdx, rdx
    div r10
    add dl, '0'
    push rdx
    inc rcx
    test rax, rax
    jne .push_digits
    mov rax, rcx
.pop_digits:
    pop rdx
    mov [rsi], dl
    inc rsi
    loop .pop_digits
    mov byte [rsi], 0
    ret
