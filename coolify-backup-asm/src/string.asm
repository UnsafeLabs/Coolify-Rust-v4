; Small string helpers using the SysV integer registers only.
%ifndef COOLIFY_STRING_ASM
%define COOLIFY_STRING_ASM

strlen_z:
    ; rdi = nul-terminated string, rax = length
    xor rax, rax
.loop:
    cmp byte [rdi + rax], 0
    je .done
    inc rax
    jmp .loop
.done:
    ret

streq_z:
    ; rdi=a, rsi=b, rax=1 if equal else 0
.loop:
    mov al, [rdi]
    mov dl, [rsi]
    cmp al, dl
    jne .no
    test al, al
    je .yes
    inc rdi
    inc rsi
    jmp .loop
.yes:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

memcpy_bytes:
    ; rdi=dst, rsi=src, rdx=len. Returns original dst in rax.
    mov rax, rdi
    test rdx, rdx
    je .done
.loop:
    mov cl, [rsi]
    mov [rdi], cl
    inc rsi
    inc rdi
    dec rdx
    jne .loop
.done:
    ret

%endif
