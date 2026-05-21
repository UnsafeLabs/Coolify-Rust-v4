; String and memory operations
section .text
    global strlen, strcmp, memcpy, memset, itoa, atoi

; strlen(s: rdi) -> rax (length, excluding null terminator)
strlen:
    xor eax, eax
    push rcx
    mov rcx, -1
    xor ecx, ecx
    dec rcx
    repne scasb
    not ecx
    dec ecx
    mov eax, ecx
    pop rcx
    ret

; strcmp(a: rdi, b: rsi) -> rax (0 if equal, negative/positive if different)
strcmp:
    push rcx
.loop:
    mov al, [rdi]
    mov cl, [rsi]
    sub al, cl
    jnz .done
    test cl, cl
    jz .done
    inc rdi
    inc rsi
    jmp .loop
.done:
    movsx rax, al
    pop rcx
    ret

; memcpy(dst: rdi, src: rsi, n: rdx) -> rax (dst)
memcpy:
    mov rax, rdi
    push rcx
    mov rcx, rdx
    rep movsb
    pop rcx
    ret

; memset(buf: rdi, val: rsi, n: rdx) -> rax (buf)
memset:
    push rcx
    mov rax, rdi
    movzx ecx, sil
    mov rcx, rdx
    mov al, sil
    rep stosb
    pop rcx
    ret

; itoa(value: rdi, buf: rsi) -> rax (pointer to end of string, null-terminated)
itoa:
    push rbx
    push rcx
    push rdx
    mov rax, rdi
    mov rbx, rsi
    add rsi, 20
    mov byte [rsi], 0
    mov rcx, 10
    test rax, rax
    jns .loop
    neg rax
    mov byte [rbx], '-'
    inc rbx
.loop:
    dec rsi
    xor edx, edx
    div rcx
    add dl, '0'
    mov [rsi], dl
    test rax, rax
    jnz .loop
    mov rax, rbx
    sub rsi, rbx
    jl .done
    push rsi
    mov rdi, rbx
    call memcpy
    pop rcx
    lea rax, [rbx + rcx]
.done:
    pop rdx
    pop rcx
    pop rbx
    ret

; atoi(s: rdi) -> rax (integer value)
atoi:
    xor eax, eax
    xor ecx, ecx
    mov r8, 1
    cmp byte [rdi], '-'
    jnz .loop
    neg r8
    inc rdi
.loop:
    movzx ecx, byte [rdi]
    test cl, cl
    jz .done
    sub ecx, '0'
    jc .done
    cmp ecx, 9
    ja .done
    imul rax, 10
    add rax, rcx
    inc rdi
    jmp .loop
.done:
    test r8, r8
    jns .exit
    neg rax
.exit:
    ret
